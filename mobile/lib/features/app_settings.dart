import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/appearance.dart';
import '../core/app_theme.dart';
import '../core/store.dart';
import '../core/strings.dart';
import 'order_history.dart';
import 'account_hub.dart';
import 'account_preview_state.dart';
import 'live_account.dart';
import '../main.dart' show reportError;

class AppSettingsScreen extends ConsumerWidget {
  const AppSettingsScreen({super.key});
  Future<void> openProfile(BuildContext context, WidgetRef ref) async {
    final demo = ref.read(demoModeProvider);
    if (!demo && db.auth.currentUser == null) {
      context.push('/account');
      return;
    }
    try {
      final data = demo
          ? ref.read(accountPreviewProvider)
          : await loadCustomerAccount();
      if (!context.mounted) return;
      final result = await showModalBottomSheet<PreviewProfile>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => ProfileDetailsEditor(
          profile: data.profile,
          locale: ref.read(localeProvider),
          emailEditable: demo,
        ),
      );
      if (result == null) return;
      if (demo) {
        await ref.read(accountPreviewProvider.notifier).profile(result);
      } else {
        await db
            .from('profiles')
            .update({'full_name': result.name, 'phone': result.phone})
            .eq('id', db.auth.currentUser!.id);
        ref.invalidate(liveAccountProvider);
      }
    } catch (_) {
      if (context.mounted) reportError(context, ref.read(localeProvider));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(localeProvider), theme = ref.watch(appearanceProvider);
    final colors = Theme.of(context).colorScheme;
    const languages = {'en': 'English', 'ar': 'العربية', 'ckb': 'کوردی'};
    return Scaffold(
      appBar: AppBar(title: Text(tr(l, 'appSettings'))),
      body: ContentList(
        children: [
          Card(
            child: ListTile(
              leading: Icon(Icons.person_outline, color: colors.primary),
              title: Text(tr(l, 'profile')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openProfile(context, ref),
            ),
          ),
          if (ref.watch(demoModeProvider) ||
              ref.watch(sessionProvider).value?.session != null)
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.location_on_outlined,
                  color: colors.primary,
                ),
                title: Text(tr(l, 'savedAddresses')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  final demo = ref.read(demoModeProvider);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => demo
                          ? const SavedAddressesScreen()
                          : const LiveAccountHub(savedAddresses: true),
                    ),
                  );
                },
              ),
            ),
          Card(
            child: ListTile(
              leading: Icon(
                Icons.palette_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(tr(l, 'appearance')),
              subtitle: Text(tr(l, 'theme_${theme.name}')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/account/settings/appearance'),
            ),
          ),
          Card(
            child: ListTile(
              leading: Icon(Icons.language, color: colors.primary),
              title: Text(tr(l, 'language')),
              trailing: PopupMenuButton<String>(
                tooltip: tr(l, 'language'),
                position: PopupMenuPosition.under,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                onSelected: ref.read(localeProvider.notifier).set,
                itemBuilder: (_) => [
                  for (final entry in languages.entries)
                    CheckedPopupMenuItem(
                      value: entry.key,
                      checked: entry.key == l,
                      child: Text(entry.value),
                    ),
                ],
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        languages[l] ?? languages['en']!,
                        style: TextStyle(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(Icons.expand_more, color: colors.onPrimaryContainer),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (ref.watch(demoModeProvider) ||
              ref.watch(sessionProvider).value?.session != null)
            Card(
              child: ExpansionTile(
                leading: Icon(Icons.tune, color: colors.primary),
                title: Text(tr(l, 'preferences')),
                children: const [_PreferenceSwitches()],
              ),
            ),
          if (ref.watch(sessionProvider).value != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.history),
                title: Text(tr(l, 'orderView_archived')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => Scaffold(
                      appBar: AppBar(title: Text(tr(l, 'orderView_archived'))),
                      body: const ContentList(
                        children: [OrderHistoryList(historyOnly: true)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class AppearanceScreen extends ConsumerStatefulWidget {
  const AppearanceScreen({super.key});
  @override
  ConsumerState<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends ConsumerState<AppearanceScreen> {
  bool saving = false;
  @override
  Widget build(BuildContext context) {
    final l = ref.watch(localeProvider),
        selected = ref.watch(appearanceProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr(l, 'appearance'))),
      body: ContentList(
        maxWidth: 600,
        children: [
          SwitchListTile.adaptive(
            title: Text(tr(l, 'reduceMotion')),
            subtitle: Text(tr(l, 'reduceMotionHint')),
            value:
                ref.watch(reducedMotionProvider) ||
                MediaQueryData.fromView(View.of(context)).disableAnimations,
            onChanged:
                saving ||
                    MediaQueryData.fromView(View.of(context)).disableAnimations
                ? null
                : (value) async {
                    if (saving) return;
                    setState(() => saving = true);
                    try {
                      await ref
                          .read(reducedMotionProvider.notifier)
                          .select(value);
                    } catch (_) {
                      if (context.mounted) reportError(context, l);
                    } finally {
                      if (mounted) setState(() => saving = false);
                    }
                  },
          ),
          Text(
            tr(l, 'appColorTheme'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(tr(l, 'appearanceHint')),
          const SizedBox(height: 20),
          for (final theme in AppColorTheme.values)
            Semantics(
              selected: selected == theme,
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: selected == theme
                        ? theme.palette.primary
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('theme-${theme.name}'),
                  onTap: saving
                      ? null
                      : () async {
                          setState(() => saving = true);
                          try {
                            await ref
                                .read(appearanceProvider.notifier)
                                .select(theme);
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(tr(l, 'themeSaveError')),
                                ),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => saving = false);
                          }
                        },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 76,
                          height: 62,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: Column(
                              children: [
                                Container(height: 12, color: theme.palette.bar),
                                Expanded(
                                  child: ColoredBox(
                                    color: theme.palette.canvas,
                                    child: Padding(
                                      padding: const EdgeInsets.all(5),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Container(
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Container(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Container(height: 10, color: theme.palette.bar),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            tr(l, 'theme_${theme.name}'),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          selected == theme
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                          color: theme.palette.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PreferenceSwitches extends ConsumerStatefulWidget {
  const _PreferenceSwitches();
  @override
  ConsumerState<_PreferenceSwitches> createState() =>
      _PreferenceSwitchesState();
}

class _PreferenceSwitchesState extends ConsumerState<_PreferenceSwitches> {
  bool saving = false;
  Future<void> save({bool? updates, bool? offers}) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      if (ref.read(demoModeProvider)) {
        await ref
            .read(accountPreviewProvider.notifier)
            .notifications(updates: updates, offers: offers);
      } else {
        await saveCustomerPreferences(updates: updates, offers: offers);
        if (mounted) ref.invalidate(liveAccountProvider);
      }
    } catch (_) {
      if (mounted) reportError(context, ref.read(localeProvider));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = ref.watch(localeProvider);
    final demo = ref.watch(demoModeProvider);
    Widget switches(AccountPreviewData data) => Column(
      children: [
        if (saving)
          LinearProgressIndicator(semanticsLabel: tr(l, 'savingChanges')),
        if (saving) Text(tr(l, 'savingChanges')),
        SwitchListTile.adaptive(
          title: Text(tr(l, 'orderUpdates')),
          subtitle: Text(
            tr(l, demo ? 'previewPreference' : 'inAppUpdatesHint'),
          ),
          value: data.orderUpdates,
          onChanged: saving ? null : (v) => save(updates: v),
        ),
        SwitchListTile.adaptive(
          title: Text(tr(l, 'offerUpdates')),
          subtitle: Text(tr(l, demo ? 'previewPreference' : 'savedPreference')),
          value: data.offers,
          onChanged: saving ? null : (v) => save(offers: v),
        ),
      ],
    );
    if (demo) return switches(ref.watch(accountPreviewProvider));
    return ref
        .watch(liveAccountProvider)
        .when(
          data: switches,
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(liveAccountProvider),
            child: Text(tr(l, 'retry')),
          ),
        );
  }
}
