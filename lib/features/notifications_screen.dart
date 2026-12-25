import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/notification_logic.dart';
import '../shared/widgets.dart';
import '../state/app_state.dart';

String _fmtMinutes(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

String _fmtDateTime(int ms) {
  if (ms <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}/${two(d.month)}/${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

/// Advanced notification settings: master/new-video toggles, permission
/// state, background check frequency, only-when-closed, quiet hours,
/// test notification, check status and baseline reset. Everything here is
/// functional and persisted (mirrored to native storage for the worker).
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  Map<String, dynamic> _status = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    try {
      final st = await context.read<AppState>().media.notifStatus();
      if (mounted) setState(() => _status = st);
    } catch (_) {}
  }

  Future<void> _pickTime(bool isStart) async {
    final state = context.read<AppState>();
    final st = state.settings;
    final current = isStart ? st.quietStartMinutes : st.quietEndMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    if (isStart) {
      st.quietStartMinutes = minutes;
    } else {
      st.quietEndMinutes = minutes;
    }
    await state.saveSettings();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.s;
    final st = state.settings;
    final permissionGranted = _status['permissionGranted'] == true;
    final mediaGranted = _status['mediaGranted'] != false;
    final lastCheckMs = (_status['lastCheckMs'] as num?)?.toInt() ?? 0;
    final knownCount = (_status['knownCount'] as num?)?.toInt() ?? 0;

    String freqLabel(int minutes) => switch (minutes) {
          15 => s.notifFreq15,
          60 => s.notifFreq60,
          360 => s.notifFreq360,
          1440 => s.notifFreq1440,
          _ => s.notifFreqManual,
        };

    return Scaffold(
      appBar: AppBar(
        title: Text(s.notifications,
            style: const TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: ListView(children: [
        SwitchListTile(
          secondary: const Icon(Icons.notifications_active_outlined),
          title: Text(s.notifEnable),
          subtitle: Text(s.notificationsSub),
          value: st.notifEnabled,
          onChanged: (v) async {
            st.notifEnabled = v;
            await state.saveSettings();
            if (v && !permissionGranted) {
              await state.media.requestNotifPermission();
            }
            _loadStatus();
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.video_library_outlined),
          title: Text(s.notifNewVideos),
          subtitle: Text(s.notifNewVideosSub),
          value: st.notifNewVideos,
          onChanged: st.notifEnabled
              ? (v) { st.notifNewVideos = v; state.saveSettings(); }
              : null,
        ),
        const Divider(),
        ListTile(
          leading: Icon(permissionGranted
              ? Icons.notifications_outlined
              : Icons.notifications_off_outlined),
          title: Text(s.notifPermission),
          subtitle: Text(permissionGranted
              ? s.notifPermissionGranted
              : s.notifPermissionDenied),
          trailing: permissionGranted
              ? const Icon(Icons.check_circle, color: Colors.green)
              : FilledButton(
                  onPressed: () async {
                    final granted =
                        await state.media.requestNotifPermission();
                    if (!granted && context.mounted) {
                      await state.media.openNotifSettings();
                    }
                    _loadStatus();
                  },
                  child: Text(s.notifGrant),
                ),
        ),
        if (!mediaGranted)
          ListTile(
            leading: const Icon(Icons.warning_amber_outlined),
            title: Text(s.notifMediaPermissionOff),
            trailing: TextButton(
              onPressed: () => state.media.openAppSettings(),
              child: Text(s.openSystemSettings),
            ),
          ),
        ListTile(
          leading: const Icon(Icons.schedule_outlined),
          title: Text(s.notifFrequency),
          trailing: DropdownButton<int>(
            value: notificationFrequencies.contains(st.notifFrequencyMinutes)
                ? st.notifFrequencyMinutes
                : 60,
            underline: const SizedBox.shrink(),
            items: [
              for (final m in notificationFrequencies)
                DropdownMenuItem(value: m, child: Text(freqLabel(m))),
            ],
            onChanged: st.notifEnabled
                ? (v) {
                    if (v != null) {
                      st.notifFrequencyMinutes = v;
                      state.saveSettings();
                    }
                  }
                : null,
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.phone_android_outlined),
          title: Text(s.notifOnlyClosed),
          subtitle: Text(s.notifOnlyClosedSub),
          value: st.notifOnlyWhenClosed,
          onChanged: st.notifEnabled
              ? (v) { st.notifOnlyWhenClosed = v; state.saveSettings(); }
              : null,
        ),
        SwitchListTile(
          secondary: const Icon(Icons.nightlight_outlined),
          title: Text(s.quietHours),
          subtitle: Text(s.quietHoursSub),
          value: st.quietHoursEnabled,
          onChanged: st.notifEnabled
              ? (v) { st.quietHoursEnabled = v; state.saveSettings(); }
              : null,
        ),
        if (st.quietHoursEnabled)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 56, end: 16),
            child: Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickTime(true),
                  icon: const Icon(Icons.bedtime_outlined, size: 18),
                  label: Text('${s.quietFrom} ${_fmtMinutes(st.quietStartMinutes)}'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickTime(false),
                  icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                  label: Text('${s.quietTo} ${_fmtMinutes(st.quietEndMinutes)}'),
                ),
              ),
            ]),
          ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.send_outlined),
          title: Text(s.notifTest),
          onTap: _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  if (!permissionGranted) {
                    await state.media.requestNotifPermission();
                  }
                  final sent = await state.media.testNotification();
                  if (context.mounted) {
                    setState(() => _busy = false);
                    snack(context,
                        sent ? s.notifTestSent : s.notifPermissionDenied);
                  }
                  _loadStatus();
                },
        ),
        ListTile(
          leading: const Icon(Icons.refresh_outlined),
          title: Text(s.notifCheckNow),
          subtitle: Text(
              '${s.notifLastCheck}: ${lastCheckMs > 0 ? _fmtDateTime(lastCheckMs) : s.notifNever}'
              ' • ${s.notifKnown}: $knownCount'),
          onTap: _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  final r = await state.media.checkNewVideos();
                  final n = (r['newCount'] as num?)?.toInt() ?? 0;
                  if (n > 0) await state.refreshLibrary(requestIfNeeded: false);
                  if (context.mounted) {
                    setState(() => _busy = false);
                    snack(context, s.notifCheckResult(n));
                  }
                  _loadStatus();
                },
        ),
        ListTile(
          leading: const Icon(Icons.restart_alt_outlined),
          title: Text(s.notifResetBaseline),
          subtitle: Text(s.notifResetBaselineSub),
          onTap: () async {
            await state.media.resetNotifBaseline();
            if (context.mounted) snack(context, s.notifBaselineDone);
            _loadStatus();
          },
        ),
        ListTile(
          leading: const Icon(Icons.tune_outlined),
          title: Text(s.notifChannelSettings),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => state.media.openNotifChannelSettings(),
        ),
        ListTile(
          leading: const Icon(Icons.battery_saver_outlined),
          title: Text(s.notifBattery),
          subtitle: Text(s.notifBatteryNote),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => state.media.openBatterySettings(),
        ),
        const SizedBox(height: 30),
      ]),
    );
  }
}
