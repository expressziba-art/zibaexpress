import 'delivery_phone_fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/store.dart';
import '../core/push_service.dart';
import '../core/feedback_widgets.dart';
import '../core/strings.dart';
import 'account_hub.dart';
import 'account_preview_state.dart';

final liveAccountProvider = FutureProvider.autoDispose<AccountPreviewData>((
  ref,
) async {
  ref.watch(sessionProvider);
  return loadCustomerAccount();
});
Future<AccountPreviewData> loadCustomerAccount() async {
  final user = db.auth.currentUser;
  if (user == null) throw StateError('Sign in required');
  final profile = await db.from('profiles').select().eq('id', user.id).single();
  final addresses = await db
      .from('addresses')
      .select('*,delivery_zones(*)')
      .eq('user_id', user.id)
      .order('id');
  String? defaultId;
  final rows = <PreviewAddress>[];
  for (final row in addresses) {
    final z = row['delivery_zones'] as Json?;
    if (row['is_default'] == true) defaultId = row['id'] as String;
    final contacts = readDeliveryContacts(row['instructions'] as String? ?? '');
    rows.add(
      PreviewAddress(
        id: row['id'] as String,
        kind: row['kind'] as String,
        name: row['full_name'] as String,
        phone: row['phone'] as String,
        extraPhones: contacts.$2,
        instructions: contacts.$1,
        zoneId: row['zone_id'] as String,
        city: (z?['city'] ?? '').toString().toLowerCase(),
        neighborhood: row['neighborhood'] as String,
        street: row['street'] as String,
      ),
    );
  }
  final name = (profile['full_name'] as String).trim();
  return AccountPreviewData(
    profile: PreviewProfile(
      name: name.isEmpty
          ? (user.email?.split('@').first ?? 'ZibaExpress')
          : name,
      email: user.email ?? '',
      phone: profile['phone'] as String,
    ),
    addresses: rows,
    defaultId: defaultId,
    orderUpdates: profile['order_updates'] as bool,
    offers: profile['offers'] as bool,
  );
}

class LiveAccountController extends AccountPreviewController {
  final AccountPreviewData initial;
  LiveAccountController(this.initial);
  @override
  AccountPreviewData build() => initial;
  String get userId => db.auth.currentUser!.id;
  @override
  Future<void> profile(PreviewProfile value) async {
    await db
        .from('profiles')
        .update({
          'full_name': value.name,
          'phone': value.phone.replaceAll(RegExp(r'[\s\-()]'), ''),
        })
        .eq('id', userId);
    state = await loadCustomerAccount();
  }

  @override
  Future<void> saveAddress(PreviewAddress value) async {
    final existing = state.addresses.any((a) => a.id == value.id);
    await db.rpc<String>(
      'save_customer_address',
      params: {
        'p_id': existing ? value.id : null,
        'p_data': {
          'full_name': value.name,
          'phone': value.phone.replaceAll(RegExp(r'[\s\-()]'), ''),
          'zone_id': value.zoneId,
          'instructions': deliveryInstructions(
            value.instructions,
            value.extraPhones,
          ),
          'neighborhood': value.neighborhood,
          'street': value.street,
          'kind': value.kind,
        },
      },
    );
    state = await loadCustomerAccount();
  }

  @override
  Future<void> removeAddress(String id) async {
    await db.rpc<void>('delete_customer_address', params: {'p_id': id});
    state = await loadCustomerAccount();
  }

  @override
  Future<void> setDefault(String id) async {
    await db.rpc<void>('set_default_address', params: {'p_id': id});
    state = await loadCustomerAccount();
  }

  @override
  Future<void> notifications({bool? updates, bool? offers}) async {
    await saveCustomerPreferences(updates: updates, offers: offers);
    state = await loadCustomerAccount();
  }
}

Future<void> saveCustomerPreferences({bool? updates, bool? offers}) async {
  await db
      .from('profiles')
      .update({'order_updates': ?updates, 'offers': ?offers})
      .eq('id', db.auth.currentUser!.id);
  if (updates == true) await PushService.instance?.sync();
  if (updates == false) await PushService.instance?.unregister();
}

class LiveAccountHub extends ConsumerWidget {
  const LiveAccountHub({super.key, this.savedAddresses = false});
  final bool savedAddresses;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(localeProvider);
    return ref
        .watch(liveAccountProvider)
        .when(
          data: (data) => ProviderScope(
            key: ValueKey(db.auth.currentUser!.id),
            overrides: [
              accountPreviewProvider.overrideWith(
                () => LiveAccountController(data),
              ),
            ],
            child: savedAddresses
                ? const SavedAddressesScreen(connected: true)
                : const AccountHub(connected: true),
          ),
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (e, s) => Scaffold(
            appBar: AppBar(title: Text(tr(l, 'account'))),
            body: Center(
              child: LoadFailure(
                language: l,
                retry: () => ref.invalidate(liveAccountProvider),
              ),
            ),
          ),
        );
  }
}
