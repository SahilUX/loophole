// App-wide ring state: which ring is ours, the connection (with reconnects), and the data we've read from it.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analysis/battery.dart';
import '../data/health_export.dart';
import '../data/record_store.dart';
import '../analysis/daily.dart';
import '../demo.dart';
import '../ui/widget_image.dart';
import 'history.dart';
import 'identity.dart';
import 'protocol.dart';
import 'ring_client.dart';

/// What went wrong, without the details: Bluetooth error text can hold the ring's name or address.
String errorKind(Object e) => e.runtimeType.toString();

enum LinkState { noRing, searching, connecting, connected }

/// What the ring measures on request, and keeps measuring until it is told to stop.
enum _Sensor {
  live('live heart rate'),
  breath('breathing mode');

  const _Sensor(this.label);
  final String label;
}

class RingController extends ChangeNotifier {
  /// Tests pass their own [connectRing] and [openStore]: no Bluetooth, no files.
  RingController({
    this.connectRing = RingClient.connect,
    this.openStore = RecordStore.open,
  });
  final Future<RingClient> Function(String id, String name) connectRing;
  final Future<RecordStore> Function(String ringName) openStore;

  String? ringId, ringName;
  LinkState link = LinkState.noRing;
  RingClient? client;
  BatteryState? state;
  BatteryMode? mode;
  LiveHr? liveHr;
  String? firmware;
  RingIdentity? identity;
  bool? spo2On;

  /// The ring's clock minus the phone's, in seconds, at the last sync. Null if the ring didn't say.
  int? clockOffset;
  List<LogEntry> events = const [];
  bool eventsLoading = false;
  String? eventsError;
  BreathSample? breath;
  bool breathRunning = false;
  final List<BatterySample> battery =
      []; // last hour of state records, for the battery-life estimate
  bool? backgroundAllowed; // Android: exempt from battery optimisation
  bool healthOn = false; // write readings to Health Connect after each sync
  String? healthStatus;
  final List<(int, int)> breathHr =
      []; // (unix time, bpm) during the current session
  bool liveRunning = false;
  bool syncing = false;
  String? message;

  /// The last [message] about something that a sync does again.
  String? _syncMessage;
  bool get syncRetries => message != null && message == _syncMessage;
  final List<Record> records = []; // sorted by timestamp

  /// Showing generated readings (lib/demo.dart): no Bluetooth, and nothing stored, exported or asked of the
  /// phone. Set by "Try with sample data" and in demo builds.
  bool demo = false;

  /// [demo] in the shipped app, which says so on screen and turns off what can't be used. A demo build keeps
  /// the look of a real ring for its screenshots.
  bool get sampleMode => demo && !kDemo;
  Timer? _demoLive, _demoBreath; // demo mode only: generated readings

  /// Clears everything and switches to demo mode. [seedDemo] fills in the readings.
  void enterDemo() {
    _reset();
    demo = true;
  }

  /// Back to the saved ring, if there is one: sample data can be opened before [load] has reached it.
  void leaveDemo() {
    if (!demo) return;
    _reset();
    notifyListeners();
    unawaited(load());
  }

  /// Demo mode filled the fields directly; tell the screens.
  void demoReady() => notifyListeners();

  /// Talking to a ring now (or pretending to, in demo mode).
  bool get connected => client != null || (demo && link == LinkState.connected);

  StreamSubscription<BatteryState>? _stateSub;
  StreamSubscription<LiveHr>? _liveSub;
  Timer? _liveStop;
  Timer? _autoSync;
  StreamSubscription<BreathSample>? _breathSub;
  Timer? _breathStop;
  bool _liveStarting = false, _breathStarting = false;
  RecordStore? _store;

  /// The stops each ring id is still owed. A stop is owed from before its start command until the ring confirms it,
  /// also after the ring is forgotten. Each start puts in a new object, so an earlier stop can't settle a later start.
  final Map<(String, _Sensor), Object> _owedStops = {};

  /// Goes up whenever the ring changes. Work that began under an older number must not touch the state.
  int _generation = 0;

  /// The last record fetched and stored, where the next sync resumes. [records] is sorted by time, so its last one can
  /// be another.
  Record? _lastStored;

  Future<void> load() async {
    final gen = ++_generation;
    final prefs = await SharedPreferences.getInstance();
    healthOn = prefs.getBool('healthOn') ?? false;
    // The pairing page shows until this is done, so sample data can be opened meanwhile.
    if (gen != _generation) return;
    ringId = prefs.getString('ringId');
    ringName = prefs.getString('ringName');
    if (ringName != null) await _openStore();
    if (gen != _generation) return;
    if (ringId != null) {
      unawaited(_connectLoop());
    } else {
      // The app may have been closed after forgetting a ring and before its widget was cleared.
      unawaited(_clearWidget());
    }
    notifyListeners();
  }

  /// Load the stored history for the current ring.
  Future<void> _openStore() async {
    final gen = _generation;
    final store = await openStore(ringName!);
    final stored = await store.load();
    if (gen != _generation) return;
    _store = store;
    _lastStored = stored.lastOrNull;
    records.clear();
    mergeRecords(records, stored);
  }

  static Future<bool> ensurePermissions() async {
    if (!Platform.isAndroid) return true; // iOS asks on first Bluetooth use
    // Android 12+ only (minSdk 31): scanning is declared neverForLocation, so no location permission is needed.
    final r = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ].request();
    return r[Permission.bluetoothScan]!.isGranted &&
        r[Permission.bluetoothConnect]!.isGranted;
  }

  /// [onFirstConnect] hears once how the first try to connect went, and nothing if the ring is forgotten first.
  Future<void> choose(
    FoundRing ring, {
    void Function(bool connected)? onFirstConnect,
  }) async {
    final forgotten = _forget();
    final gen = _generation; // forget() has already moved it on
    await forgotten;
    if (gen != _generation) return;
    final prefs = await SharedPreferences.getInstance();
    if (gen != _generation) return;
    await prefs.setString('ringId', ring.id);
    if (gen != _generation) return;
    await prefs.setString('ringName', ring.name);
    if (gen != _generation) return;
    ringId = ring.id;
    ringName = ring.name;
    await _openStore();
    if (gen != _generation) return;
    unawaited(_connectLoop(onFirstConnect));
    notifyListeners();
  }

  /// Ends once the readings are off the home screen too.
  Future<void> forget() async {
    final forgotten = _forget();
    final cleared = _widgetWrites;
    notifyListeners();
    await forgotten;
    await cleared;
  }

  Future<void> _forget() async {
    final c = client;
    _reset();
    unawaited(_clearWidget());
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('ringId');
    await prefs.remove('ringName');
    if (c == null) return;
    await _sendOwedStops(c);
    await c.disconnect();
  }

  /// Back to having no ring. The stored readings stay in their file, and settings of the app or phone stay.
  void _reset() {
    _generation++;
    _closeLink();
    _demoLive?.cancel();
    _demoBreath?.cancel();
    demo = false;
    link = LinkState.noRing;
    ringId = null;
    ringName = null;
    state = null;
    mode = null;
    firmware = null;
    identity = null;
    spo2On = null;
    clockOffset = null;
    battery.clear();
    events = const [];
    eventsLoading = false;
    eventsError = null;
    liveHr = null;
    _liveStarting = false;
    breath = null;
    breathHr.clear();
    _breathStarting = false;
    syncing = false;
    healthStatus = null;
    message = null;
    records.clear();
    _store = null;
    _lastStored = null;
  }

  /// Drops what belongs to one connection. A measurement ends with it, and its stop stays owed.
  void _closeLink() {
    _autoSync?.cancel();
    _stateSub?.cancel();
    _liveSub?.cancel();
    _liveStop?.cancel();
    liveRunning = false;
    _breathSub?.cancel();
    _breathStop?.cancel();
    breathRunning = false;
    client = null;
  }

  Future<void> _connectLoop([void Function(bool connected)? onFirstTry]) async {
    final gen = ++_generation;
    while (gen == _generation && ringId != null) {
      link = LinkState.connecting;
      notifyListeners();
      try {
        final c = await connectRing(ringId!, ringName ?? 'ring');
        if (gen != _generation) {
          await _sendOwedStops(c);
          await c.disconnect();
          return;
        }
        client = c;
        link = LinkState.connected;
        message = null;
        _stateSub = c.states.listen((s) {
          state = s;
          _addBattery(s);
          notifyListeners();
        });
        notifyListeners();
        unawaited(_afterConnect(c));
        onFirstTry?.call(true);
        onFirstTry = null;
        // The ring writes a record every few minutes; pull them while we're connected.
        _autoSync = Timer.periodic(const Duration(minutes: 10), (_) => sync());
        await c.disconnected;
      } catch (e) {
        if (gen != _generation) return;
        message = 'Can\'t reach your ring. Is it nearby, and not connected to another phone?';
        onFirstTry?.call(false);
        onFirstTry = null;
      }
      if (gen != _generation) return;
      _closeLink();
      link = LinkState.searching;
      notifyListeners();
      await Future<void>.delayed(const Duration(seconds: 5));
    }
  }

  Future<void> _afterConnect(RingClient c) async {
    try {
      await _sendOwedStops(c);
      if (client != c) return;
      if (state == null) {
        final s = await c.readState();
        if (client != c) return;
        state ??= s;
      }
      if (state != null) _addBattery(state!);
      await checkBackground(request: true);
      if (client != c) return;
      final d = await c.diag();
      if (client != c) return;
      mode = d.mode;
      spo2On = d.spo2On;
      notifyListeners();
      if (firmware == null) {
        final f = await c.firmware().catchError((_) => null);
        if (client != c) return;
        firmware = f;
      }
      if (identity == null) {
        final sn = await c.serial();
        if (client != c) return;
        if (sn != null) identity = parseIdentity(sn);
        notifyListeners();
      }
      await sync();
    } catch (e) {
      if (client != c) return;
      message = 'Ring connected, but a read failed (${errorKind(e)}).';
      notifyListeners();
    }
  }

  /// Download history records newer than the last ones we have.
  ///
  /// Like the commands below, true when it worked, false when it or a stop the ring was owed failed, and null when
  /// nothing was tried or the ring changed meanwhile. The screens use this to tell the person who asked; automatic
  /// calls ignore it.
  Future<bool?> sync() async {
    if (demo) {
      if (syncing || !connected) return null;
      final gen = _generation;
      syncing = true;
      notifyListeners();
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (gen != _generation) return null;
      syncing = false;
      notifyListeners();
      return true;
    }
    final c = client;
    if (c == null || syncing) return null;
    final gen = _generation;
    final oldMessage = message;
    var ok = true;
    syncing = true;
    notifyListeners();
    try {
      final stopped = await _sendOwedStops(c);
      ok = stopped;
      final offset = await _readClockOffset(c);
      if (gen != _generation) return null;
      clockOffset = offset;
      final (first, last) = await c.historyBounds();
      if (last != null) {
        final got = await fetchHistory(
          newest: _lastStored,
          first: first,
          last: last,
          request: c.records,
        );
        if (gen != _generation) return null;
        if (got.isEmpty) {
          // The range says there are records, and a reply begins with a known one, so this is no answer.
          throw TimeoutException('no history');
        }
        final added = newRecords(records, got);
        // Stored first: if that fails, they must not look stored, or they are never asked for again.
        if (added.isNotEmpty) await _store?.append(added);
        if (gen != _generation) return null;
        mergeRecords(records, added);
        _lastStored = got.last;
        if (first != null && first > last && got.last.index == 0xFFFF) {
          // The range goes on from 0, and that part didn't come.
          throw TimeoutException('no history from 0');
        }
      }
      // A message that appeared while syncing is about something else.
      if (gen == _generation && stopped && message == oldMessage) {
        message = null;
      }
    } catch (e) {
      ok = false;
      if (gen == _generation) {
        message = _syncMessage = 'Sync failed (${errorKind(e)}).';
      }
    } finally {
      if (gen == _generation) {
        syncing = false;
        notifyListeners();
      }
    }
    if (healthOn && gen == _generation) unawaited(exportHealth());
    return gen == _generation ? ok : null;
  }

  /// Null when the ring doesn't say: that must not stop a sync.
  Future<int?> _readClockOffset(RingClient c) async {
    try {
      final ring = await c.ringTime();
      return ring - DateTime.now().millisecondsSinceEpoch ~/ 1000;
    } catch (_) {
      return null;
    }
  }

  Future<bool?> setMode(BatteryMode m) async {
    if (demo) {
      mode = m;
      notifyListeners();
      return true;
    }
    final c = client;
    if (c == null) return null;
    final gen = _generation;
    var ok = false;
    try {
      ok = await c.setMode(m);
      if (gen != _generation) return null;
      if (ok) mode = m;
      message = ok ? null : 'The ring refused that mode change.';
    } catch (e) {
      if (gen != _generation) return null;
      message = 'The mode change failed (${errorKind(e)}).';
    }
    notifyListeners();
    return ok;
  }

  /// A start, or the stop after a failed one, still waits for the ring: another start would be ignored.
  bool get liveStarting => _liveStarting;
  bool get breathStarting => _breathStarting;
  bool get canStartSensor => connected && !_liveStarting && !_breathStarting;

  Future<bool?> startLiveHr() async {
    if (demo) {
      if (liveRunning || !connected) return null;
      liveRunning = true;
      var n = 0;
      _demoLive = Timer.periodic(const Duration(seconds: 1), (_) {
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        liveHr = LiveHr(now, 64 + (n++ % 7), 90, 48, 0, null);
        notifyListeners();
      });
      _liveStop = Timer(const Duration(minutes: 2), stopLiveHr);
      notifyListeners();
      return true;
    }
    final c = client;
    if (c == null || liveRunning || _liveStarting || _breathStarting) {
      return null;
    }
    final gen = _generation;
    _liveStarting = true;
    notifyListeners();
    var stopping = false;
    final key = (c.deviceId, _Sensor.live);
    final owed = _owedStops[key];
    final mine = _owedStops[key] = Object();
    try {
      final ok = await c.startLiveHr();
      if (!ok) _restoreOwedStop(key, mine, owed);
      if (client != c) return null;
      if (!ok) {
        message =
            'The ring refused live heart rate. Critical mode may block it.';
        notifyListeners();
        return false;
      }
    } catch (e) {
      if (gen != _generation) return null;
      message = 'Live heart rate didn\'t start (${errorKind(e)}).';
      notifyListeners();
      // The ring may have started without answering. The person hears of the failure now; no start until the stop ends.
      if (client == c) {
        stopping = true;
        unawaited(
          _stop(c, _Sensor.live).whenComplete(() {
            if (gen != _generation) return;
            _liveStarting = false;
            notifyListeners();
          }),
        );
      }
      return false;
    } finally {
      if (!stopping && gen == _generation) {
        _liveStarting = false;
        notifyListeners();
      }
    }
    message = null;
    liveRunning = true;
    _liveSub = c.liveHr.listen((x) {
      liveHr = x;
      notifyListeners();
    });
    _liveStop = Timer(
      const Duration(minutes: 2),
      stopLiveHr,
    ); // never leave the sensors running
    notifyListeners();
    return true;
  }

  Future<void> stopLiveHr() async {
    final gen = _generation;
    _liveStop?.cancel();
    if (demo) _demoLive?.cancel();
    await _liveSub?.cancel();
    final c = client;
    if (liveRunning && c != null) await _stop(c, _Sensor.live);
    // On a new link, another session may be running by now.
    if (gen != _generation || client != c) return;
    liveRunning = false;
    notifyListeners();
  }

  Future<bool?> setSpo2(bool on) async {
    if (demo) {
      spo2On = on;
      notifyListeners();
      return true;
    }
    final c = client;
    if (c == null) return null;
    final gen = _generation;
    var ok = false;
    try {
      ok = await c.setSpo2(on);
      if (gen != _generation) return null;
      if (ok) {
        spo2On = on;
        message = null;
      } else {
        message = 'The ring refused that SpO2 change.';
      }
    } catch (e) {
      if (gen != _generation) return null;
      message = 'The SpO2 change failed (${errorKind(e)}).';
    }
    notifyListeners();
    return ok;
  }

  Future<void> loadEvents() async {
    if (eventsLoading) return;
    if (!connected) {
      eventsError = 'Connect your ring to read its activity.';
      notifyListeners();
      return;
    }
    if (demo) {
      events = demoEvents();
      eventsError = null;
      notifyListeners();
      return;
    }
    final gen = _generation;
    eventsLoading = true;
    eventsError = null;
    notifyListeners();
    try {
      final got = await client!.events();
      if (gen == _generation) events = got.reversed.toList();
    } catch (e) {
      if (gen == _generation) {
        eventsError = 'Couldn\'t read the ring\'s event log (${errorKind(e)}).';
      }
    } finally {
      if (gen == _generation) {
        eventsLoading = false;
        notifyListeners();
      }
    }
  }

  /// Breathing mode streams HR about once a second; it uses the sensors, so it always stops after [length].
  Future<bool?> startBreath(Duration length) async {
    if (demo) {
      if (breathRunning || !connected) return null;
      final gen = _generation;
      if (liveRunning) await stopLiveHr();
      if (gen != _generation) return null;
      breathHr.clear();
      breathRunning = true;
      var n = 0;
      _demoBreath = Timer.periodic(const Duration(seconds: 1), (_) {
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        breath = BreathSample(now, 72 - (n ~/ 6).clamp(0, 9), 90, 50, 60, null);
        breathHr.add((now, breath!.hr));
        n++;
        notifyListeners();
      });
      _breathStop = Timer(length, stopBreath);
      notifyListeners();
      return true;
    }
    final c = client;
    if (c == null || breathRunning || _breathStarting || _liveStarting) {
      return null;
    }
    final gen = _generation;
    _breathStarting = true;
    notifyListeners();
    var stopping = false;
    final key = (c.deviceId, _Sensor.breath);
    try {
      if (liveRunning) await stopLiveHr();
      if (client != c) return null;
      breathHr.clear();
      breath = null;
      final owed = _owedStops[key];
      final mine = _owedStops[key] = Object();
      final ok = await c.startBreath();
      if (!ok) _restoreOwedStop(key, mine, owed);
      if (client != c) return null;
      if (!ok) {
        message = 'The ring refused breathing mode.';
        notifyListeners();
        return false;
      }
    } catch (e) {
      if (gen != _generation) return null;
      message = 'Breathing mode didn\'t start (${errorKind(e)}).';
      notifyListeners();
      // The ring may have started without answering. The person hears of the failure now; no start until the stop ends.
      if (client == c) {
        stopping = true;
        unawaited(
          _stop(c, _Sensor.breath).whenComplete(() {
            if (gen != _generation) return;
            _breathStarting = false;
            notifyListeners();
          }),
        );
      }
      return false;
    } finally {
      if (!stopping && gen == _generation) {
        _breathStarting = false;
        notifyListeners();
      }
    }
    message = null;
    breathRunning = true;
    _breathSub = c.breath.listen((b) {
      breath = b;
      if (b.hr > 0) breathHr.add((b.timestamp, b.hr));
      notifyListeners();
    });
    _breathStop = Timer(length, stopBreath);
    notifyListeners();
    return true;
  }

  Future<void> stopBreath() async {
    final gen = _generation;
    _breathStop?.cancel();
    if (demo) _demoBreath?.cancel();
    await _breathSub?.cancel();
    final c = client;
    if (breathRunning && c != null) await _stop(c, _Sensor.breath);
    // On a new link, another session may be running by now.
    if (gen != _generation || client != c) return;
    breathRunning = false;
    notifyListeners();
  }

  /// Tells the ring to stop [sensor]. Returns false if the ring doesn't confirm; the stop then stays owed.
  Future<bool> _stop(RingClient c, _Sensor sensor) async {
    final key = (c.deviceId, sensor);
    final owed = _owedStops[key];
    var ok = false;
    try {
      ok = await switch (sensor) {
        _Sensor.live => c.stopLiveHr(),
        _Sensor.breath => c.stopBreath(),
      };
    } catch (_) {
      // no answer: the same as a refusal
    }
    if (ok && identical(_owedStops[key], owed)) _owedStops.remove(key);
    // Two stops can overlap; the ring may refuse the second.
    if (ok || !_owedStops.containsKey(key)) return true;
    if (client == c) {
      message = _syncMessage =
          'The ring didn\'t confirm that ${sensor.label} stopped. Loophole tries again at the next sync.';
      notifyListeners();
    }
    return false;
  }

  /// Sends the stops [c]'s ring is owed. Not during a session on [c]: whether one sensor's stop disturbs the other is
  /// unknown.
  Future<bool> _sendOwedStops(RingClient c) async {
    bool busy() =>
        client == c &&
        (liveRunning || _liveStarting || breathRunning || _breathStarting);
    var ok = true;
    for (final sensor in _Sensor.values) {
      if (busy()) break;
      if (!_owedStops.containsKey((c.deviceId, sensor))) continue;
      if (!await _stop(c, sensor)) ok = false;
    }
    return ok;
  }

  /// The ring refused the start that put in [mine], so only a stop that was [owed] before is owed now. A late
  /// refusal changes nothing: a newer start may own the entry by then, or the stop was confirmed.
  void _restoreOwedStop((String, _Sensor) key, Object mine, Object? owed) {
    if (!identical(_owedStops[key], mine)) return;
    if (owed == null) {
      _owedStops.remove(key);
    } else {
      _owedStops[key] = owed;
    }
  }

  Future<void> setHealth(bool on) async {
    if (demo) {
      // Demo readings are made up: never write them anywhere. The switch moves only in a demo build, so the
      // person's own setting is still there after sample mode.
      if (kDemo) {
        healthOn = on;
        notifyListeners();
      }
      return;
    }
    if (ringName == null) return;
    final h = HealthExport(ringName!);
    if (on) {
      if (!await h.available()) {
        healthStatus = 'Health Connect isn\'t available on this phone.';
        notifyListeners();
        return;
      }
      if (!await h.requestPermission()) {
        healthStatus = 'Permission not granted.';
        notifyListeners();
        return;
      }
    }
    healthOn = on;
    (await SharedPreferences.getInstance()).setBool('healthOn', on);
    healthStatus = null;
    notifyListeners();
    if (on) await exportHealth();
  }

  Future<void> exportHealth() async {
    if (demo || ringName == null || records.isEmpty) return;
    final gen = _generation;
    try {
      // A copy: the list is refilled when the ring changes.
      final sent = await HealthExport(ringName!).export(List.of(records));
      if (gen != _generation) return;
      healthStatus = switch (sent) {
        null => 'Permission not granted.',
        (final n, final skipped) =>
          'Last sent ${DateTime.now().toString().substring(11, 16)}: $n new readings'
              '${skipped > 0 ? ', $skipped skipped' : ''}',
      };
    } catch (e) {
      if (gen != _generation) return;
      healthStatus = 'Couldn\'t write to Health Connect (${errorKind(e)}).';
    }
    notifyListeners();
  }

  DateTime? _widgetAt;

  /// The widget's file and settings are changed by one call at a time, in order.
  Future<void> _widgetWrites = Future.value();

  Future<void> _writeWidget(Future<void> Function(File image) write) =>
      _widgetWrites = _widgetWrites.then((_) async {
        try {
          final dir = await getApplicationSupportDirectory();
          await write(File('${dir.path}/widget.png'));
          await HomeWidget.updateWidget(androidName: 'RingWidgetProvider');
        } on Object catch (e) {
          debugPrint(
            'Loophole widget update failed (${errorKind(e)})',
          ); // e.g. no widget placed
        }
      });

  /// A forgotten ring's readings must not stay on the home screen.
  Future<void> _clearWidget() {
    _widgetAt = null;
    return _writeWidget((image) async {
      if (await image.exists()) await image.delete();
      await HomeWidget.saveWidgetData<String>('widget_image', null);
    });
  }

  /// Push the latest numbers to the home-screen widget (at most once a minute).
  Future<void> updateWidget({bool force = false}) async {
    if (demo) return;
    final now = DateTime.now();
    if (!force &&
        _widgetAt != null &&
        now.difference(_widgetAt!) < const Duration(minutes: 1)) {
      return;
    }
    _widgetAt = now;
    final gen = _generation;
    try {
      final s = state;
      final lastHr = records.reversed
          .map((r) => r.validHr)
          .whereType<int>()
          .firstOrNull;
      final ns = nights(records, days: 21);
      final today = DateTime(now.year, now.month, now.day);
      final rec = ns.isNotEmpty && ns.last.day == today
          ? recovery(ns, ns.last).score
          : null;
      final hh =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      final png = await renderWidgetPng(
        battery: s?.batteryPct,
        charging: s?.charging ?? false,
        batteryLeft: s == null ? 'Battery' : batteryEstimate.label,
        hr: liveRunning && liveHr != null ? liveHr!.hr : lastHr,
        recovery: rec,
        status: 'Updated $hh',
        connected: link == LinkState.connected,
      );
      await _writeWidget((image) async {
        if (gen != _generation) return;
        await image.writeAsBytes(png, flush: true);
        await HomeWidget.saveWidgetData<String>('widget_image', image.path);
      });
    } on Object catch (e) {
      debugPrint('Loophole widget drawing failed (${errorKind(e)})');
    }
  }

  void _addBattery(BatteryState s) {
    final now = DateTime.now();
    battery
      ..add(BatterySample(now, s.batteryPct, s.microamps, s.charging))
      ..removeWhere((b) => now.difference(b.time) > const Duration(hours: 1));
    updateWidget();
  }

  BatteryEstimate get batteryEstimate =>
      estimateBattery(battery, cellMah: state?.cellMah);

  /// Android may stop background Bluetooth apps under battery optimisation; ask once to be exempt.
  Future<void> checkBackground({bool request = false}) async {
    if (!Platform.isAndroid) {
      backgroundAllowed = true;
      return;
    }
    var st = await Permission.ignoreBatteryOptimizations.status;
    final prefs = await SharedPreferences.getInstance();
    if (!st.isGranted &&
        request &&
        !(prefs.getBool('askedBackground') ?? false)) {
      await prefs.setBool('askedBackground', true);
      st = await Permission.ignoreBatteryOptimizations.request();
    }
    backgroundAllowed = st.isGranted;
    notifyListeners();
  }

  Future<void> allowBackground() async {
    if (demo || !Platform.isAndroid) return;
    final st = await Permission.ignoreBatteryOptimizations.request();
    backgroundAllowed = st.isGranted;
    notifyListeners();
  }
}
