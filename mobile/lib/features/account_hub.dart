import '../core/currency_text.dart';
import 'delivery_phone_fields.dart';
import 'verify_buyer_phone.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/brand.dart';
import '../core/appearance.dart';
import '../core/store.dart';
import '../core/push_service.dart';
import '../core/strings.dart';
import '../main.dart' show money, reportError;
import 'account_preview_state.dart';
import 'order_history.dart';

class AccountHub extends ConsumerStatefulWidget {
  final bool connected;
  const AccountHub({super.key, this.connected = false});
  @override
  ConsumerState<AccountHub> createState() => _AccountHubState();
}

class _AccountHubState extends ConsumerState<AccountHub> {
  bool saving = false;
  Future<void> perform(Future<void> Function() action) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await action();
    } catch (_) {
      if (mounted) reportError(context, ref.read(localeProvider));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = ref.watch(localeProvider),
        data = ref.watch(accountPreviewProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(l, 'account')),
        actions: [
          IconButton(
            tooltip: tr(l, 'appSettings'),
            onPressed: () => context.push('/account/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
          if (widget.connected)
            IconButton(
              tooltip: tr(l, 'logout'),
              onPressed: () => perform(() async {
                await PushService.instance?.unregister();
                await db.auth.signOut();
              }),
              icon: const Icon(Icons.logout),
            ),
        ],
        backgroundColor: Colors.white,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppPalette.of(context).bar,
                      Theme.of(context).colorScheme.primary,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: const Color(0x33ffffff),
                      child: Text(
                        data.profile.name.characters.first.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            data.profile.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            tr(l, 'accountTagline'),
                            style: const TextStyle(
                              color: Color(0xffece0ff),
                              fontSize: 12,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                tr(
                  l,
                  widget.connected
                      ? 'accountConnectedNotice'
                      : 'accountPreviewNotice',
                ),
                style: const TextStyle(
                  color: Brand.muted,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              if (!widget.connected)
                Text(
                  tr(l, 'orders'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              const SizedBox(height: 12),
              if (widget.connected) const OrderHistoryList(),
              if (!widget.connected) ...[
                Text(
                  tr(l, 'sampleOrdersNotice'),
                  style: const TextStyle(color: Brand.muted, fontSize: 12),
                ),
                const SizedBox(height: 14),
                _order(l, 'DEMO-1048', 'preparing', 44000, 'headphonesSample'),
                const SizedBox(height: 14),
                _order(l, 'DEMO-1042', 'delivered', 50000, 'sneakersSample'),
              ],
              const SizedBox(height: 24),
              Center(
                child: Text(
                  tr(l, 'storeTagline'),
                  style: const TextStyle(color: Brand.muted, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detail(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary, size: 21),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: Brand.muted),
              ),
              const SizedBox(height: 4),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    ),
  );
  Widget _order(
    String l,
    String number,
    String status,
    int total,
    String product,
  ) {
    const steps = [
      'placed',
      'confirmed',
      'preparing',
      'shipped',
      'out_for_delivery',
      'delivered',
    ];
    final current = steps.indexOf(status);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Brand.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        title: Text(
          '#$number',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 7),
          child: CurrencyText(
            '${tr(l, status)} · ${money(total, l)}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontSize: 12,
            ),
          ),
        ),
        childrenPadding: const EdgeInsets.all(18),
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              '1 × ${tr(l, product)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 12),
          _detail(
            Icons.payments_outlined,
            tr(l, 'paymentMethod'),
            tr(l, 'cod'),
          ),
          for (var i = 0; i < steps.length; i++)
            Row(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Icon(
                    i <= current
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: i <= current
                        ? Theme.of(context).colorScheme.primary
                        : Brand.muted,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    tr(l, steps[i]),
                    style: TextStyle(
                      color: i <= current ? Brand.ink : Brand.muted,
                      fontWeight: i == current
                          ? FontWeight.w800
                          : FontWeight.w400,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class ProfileDetailsEditor extends StatefulWidget {
  final bool emailEditable;
  final PreviewProfile profile;
  final String locale;
  const ProfileDetailsEditor({
    super.key,
    required this.profile,
    required this.locale,
    this.emailEditable = true,
  });
  @override
  State<ProfileDetailsEditor> createState() => ProfileDetailsEditorState();
}

class ProfileDetailsEditorState extends State<ProfileDetailsEditor> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.profile.name),
      email = TextEditingController(text: widget.profile.email),
      phone = TextEditingController(text: widget.profile.phone);

  bool verifying = false;
  String label(String en, String ar, String ku) => widget.locale == 'ar'
      ? ar
      : widget.locale == 'ckb'
      ? ku
      : en;
  bool get verified =>
      db.auth.currentUser?.phoneConfirmedAt != null &&
      normalizeBuyerPhone(db.auth.currentUser?.phone ?? '') ==
          normalizeBuyerPhone(phone.text);
  Future<void> save() async {
    if (verifying || !form.currentState!.validate()) return;
    setState(() => verifying = true);
    try {
      if (!widget.emailEditable && !verified) {
        final accepted = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => VerifyBuyerPhone(initialPhone: phone.text.trim()),
          ),
        );
        if (!mounted || accepted != true) return;
        phone.text = normalizeBuyerPhone(db.auth.currentUser?.phone ?? '');
        if (!verified) return;
      }
      if (!mounted) return;
      Navigator.pop(
        context,
        PreviewProfile(
          name: name.text.trim(),
          email: email.text.trim(),
          phone: widget.emailEditable
              ? phone.text.trim()
              : normalizeBuyerPhone(phone.text),
        ),
      );
    } finally {
      if (mounted) setState(() => verifying = false);
    }
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.locale;
    return _EditorShell(
      title: tr(l, 'editProfile'),
      child: Form(
        key: form,
        child: Column(
          children: [
            _field(
              name,
              tr(l, 'name'),
              (v) => (v ?? '').trim().length < 2 ? tr(l, 'required') : null,
            ),
            _field(
              email,
              tr(l, 'email'),
              (v) =>
                  !RegExp(
                    r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                  ).hasMatch((v ?? '').trim())
                  ? tr(l, 'invalidEmail')
                  : null,
              keyboard: TextInputType.emailAddress,
              readOnly: !widget.emailEditable,
            ),
            _field(
              phone,
              tr(l, 'phone'),
              (v) =>
                  !RegExp(
                    r'^\+?[0-9]{10,15}$',
                  ).hasMatch((v ?? '').replaceAll(RegExp(r'[\s\-()]'), ''))
                  ? tr(l, 'invalidPhone')
                  : null,
              keyboard: TextInputType.phone,
            ),

            if (!widget.emailEditable)
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: phone,
                builder: (context, value, child) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Icon(
                        verified ? Icons.verified : Icons.sms_outlined,
                        size: 18,
                        color: verified
                            ? Colors.green
                            : Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          verified
                              ? label(
                                  'Phone verified',
                                  'تم تأكيد رقم الهاتف',
                                  'ژمارەی تەلەفۆن پشتڕاست کراوەتەوە',
                                )
                              : label(
                                  'Verify this number by SMS before saving.',
                                  'أكّد هذا الرقم برمز SMS قبل الحفظ.',
                                  'پێش پاشەکەوتکردن ئەم ژمارەیە بە کۆدی SMS پشتڕاست بکەرەوە.',
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            FilledButton(
              onPressed: verifying ? null : save,
              child: Text(
                verifying
                    ? label('Verifying…', 'جارٍ التحقق…', 'پشتڕاستکردنەوە…')
                    : tr(l, 'saveChanges'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddressEditor extends StatefulWidget {
  final List<Json>? zones;
  final PreviewAddress? address;
  final PreviewProfile profile;
  final String locale;
  const _AddressEditor({
    this.zones,
    this.address,
    required this.profile,
    required this.locale,
  });
  @override
  State<_AddressEditor> createState() => _AddressEditorState();
}

class _AddressEditorState extends State<_AddressEditor> {
  late List<String> extraPhones = widget.address?.extraPhones ?? [];
  late String? zoneId = widget.address?.zoneId;
  final form = GlobalKey<FormState>();
  late final fields = {
    'name': TextEditingController(
      text: widget.address?.name ?? widget.profile.name,
    ),
    'phone': TextEditingController(
      text:
          widget.address?.phone ??
          (widget.zones != null && (db.auth.currentUser?.phone ?? '').isNotEmpty
              ? normalizeBuyerPhone(db.auth.currentUser!.phone!)
              : widget.profile.phone),
    ),
    'neighborhood': TextEditingController(
      text: widget.address?.neighborhood ?? '',
    ),
    'street': TextEditingController(text: widget.address?.street ?? ''),
  };
  late String city = widget.address?.city ?? 'erbil',
      kind = widget.address?.kind ?? 'homeAddress';
  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.locale;
    return _EditorShell(
      title: tr(l, widget.address == null ? 'addAddress' : 'editAddress'),
      child: Form(
        key: form,
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              initialValue: kind,
              decoration: InputDecoration(labelText: tr(l, 'addressLabel')),
              items: [
                for (final key in [
                  'homeAddress',
                  'workAddress',
                  'otherAddress',
                ])
                  DropdownMenuItem(value: key, child: Text(tr(l, key))),
              ],
              onChanged: (v) => kind = v!,
            ),
            const SizedBox(height: 16),
            for (final entry in fields.entries)
              if (entry.key == 'phone')
                DeliveryPhoneFields(
                  primary: entry.value,
                  primaryReadOnly:
                      widget.address?.phone.isNotEmpty == true ||
                      widget.profile.phone.isNotEmpty ||
                      (widget.zones != null &&
                          (db.auth.currentUser?.phone ?? '').isNotEmpty),
                  language: l,
                  initial: extraPhones,
                  onChanged: (v) => extraPhones = v,
                )
              else
                _field(
                  entry.value,
                  tr(l, entry.key),
                  (value) {
                    final v = (value ?? '').trim();
                    if (v.length < 2) return tr(l, 'required');
                    if (entry.key == 'phone' &&
                        !RegExp(
                          r'^\+?[0-9]{10,15}$',
                        ).hasMatch(v.replaceAll(RegExp(r'[\s\-()]'), ''))) {
                      return tr(l, 'invalidPhone');
                    }
                    return null;
                  },
                  keyboard: entry.key == 'phone'
                      ? TextInputType.phone
                      : TextInputType.text,
                ),
            if (widget.zones == null)
              DropdownButtonFormField<String>(
                initialValue: city,
                decoration: InputDecoration(labelText: tr(l, 'zone')),
                items: [
                  for (final c in ['erbil', 'sulaymaniyah', 'duhok'])
                    DropdownMenuItem(value: c, child: Text(tr(l, c))),
                ],
                onChanged: (v) => city = v!,
              ),
            if (widget.zones != null && widget.zones!.isEmpty)
              Text(tr(l, 'noDeliveryAreas')),
            if (widget.zones != null && widget.zones!.isNotEmpty)
              DropdownButtonFormField<String>(
                initialValue: widget.zones!.any((z) => z['id'] == zoneId)
                    ? zoneId
                    : null,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr(l, 'zone')),
                items: [
                  for (final zone in widget.zones!)
                    DropdownMenuItem(
                      value: zone['id'] as String,
                      child: Text(
                        '${zone['governorate']} · ${zone['city']}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  zoneId = value;
                  city =
                      (widget.zones!.firstWhere((z) => z['id'] == value)['city']
                              as String)
                          .toLowerCase();
                },
                validator: (v) => v == null ? tr(l, 'required') : null,
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: widget.zones != null && widget.zones!.isEmpty
                  ? null
                  : () {
                      if (form.currentState!.validate()) {
                        Navigator.pop(
                          context,
                          PreviewAddress(
                            id:
                                widget.address?.id ??
                                DateTime.now().microsecondsSinceEpoch
                                    .toString(),
                            kind: kind,
                            name: fields['name']!.text.trim(),
                            phone: fields['phone']!.text.trim(),
                            extraPhones: extraPhones
                                .where((n) => n.trim().isNotEmpty)
                                .toList(),
                            instructions: widget.address?.instructions ?? '',
                            city: city,
                            zoneId: zoneId,
                            neighborhood: fields['neighborhood']!.text.trim(),
                            street: fields['street']!.text.trim(),
                          ),
                        );
                      }
                    },
              child: Text(tr(l, 'saveChanges')),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _field(
  TextEditingController controller,
  String label,
  String? Function(String?) validate, {
  TextInputType keyboard = TextInputType.text,
  bool readOnly = false,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 16),
  child: TextFormField(
    controller: controller,
    readOnly: readOnly,
    keyboardType: keyboard,
    decoration: InputDecoration(labelText: label),
    validator: validate,
  ),
);

class _EditorShell extends StatelessWidget {
  final String title;
  final Widget child;
  const _EditorShell({required this.title, required this.child});
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .9,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 23,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 20),
            child,
          ],
        ),
      ),
    ),
  );
}

class SavedAddressesScreen extends ConsumerStatefulWidget {
  const SavedAddressesScreen({super.key, this.connected = false});
  final bool connected;
  @override
  ConsumerState<SavedAddressesScreen> createState() =>
      _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends ConsumerState<SavedAddressesScreen> {
  bool saving = false;
  Future<void> perform(Future<void> Function() action) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await action();
    } catch (_) {
      if (mounted) reportError(context, ref.read(localeProvider));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> editAddress([PreviewAddress? address]) async {
    List<Json>? zones;
    if (widget.connected) {
      try {
        zones = await ref.read(zonesProvider.future);
      } catch (_) {
        if (mounted) reportError(context, ref.read(localeProvider));
        return;
      }
    }
    if (!mounted) return;
    final result = await showModalBottomSheet<PreviewAddress>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => _AddressEditor(
        zones: zones,
        address: address,
        profile: ref.read(accountPreviewProvider).profile,
        locale: ref.read(localeProvider),
      ),
    );
    if (result != null && mounted) {
      await perform(
        () => ref.read(accountPreviewProvider.notifier).saveAddress(result),
      );
    }
  }

  Widget _section(String title, List<Widget> children) => Material(
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: Brand.border),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final l = ref.watch(localeProvider);
    final data = ref.watch(accountPreviewProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr(l, 'savedAddresses'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.icon(
              onPressed: () => editAddress(),
              icon: const Icon(Icons.add),
              label: Text(tr(l, 'addAddress')),
            ),
          ),
          const SizedBox(height: 14),
          if (data.addresses.isEmpty)
            _section(tr(l, 'savedAddresses'), [Text(tr(l, 'noAddresses'))]),
          for (final a in data.addresses)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _section(tr(l, a.kind), [
                if (data.defaultId == a.id)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Chip(
                      label: Text(tr(l, 'defaultAddress')),
                      side: BorderSide.none,
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.primaryContainer,
                    ),
                  ),
                Text(
                  a.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(a.phone),
                for (final phone in a.extraPhones) Text(phone),
                Text('${tr(l, a.city)} · ${a.neighborhood}'),
                Text(a.street),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: () => editAddress(a),
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: Text(tr(l, 'edit')),
                    ),
                    if (data.defaultId != a.id)
                      TextButton(
                        onPressed: () => perform(
                          () => ref
                              .read(accountPreviewProvider.notifier)
                              .setDefault(a.id),
                        ),
                        child: Text(tr(l, 'makeDefault')),
                      ),
                    TextButton.icon(
                      onPressed: () => perform(
                        () => ref
                            .read(accountPreviewProvider.notifier)
                            .removeAddress(a.id),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 17),
                      label: Text(tr(l, 'remove')),
                    ),
                  ],
                ),
              ]),
            ),
        ],
      ),
    );
  }
}
