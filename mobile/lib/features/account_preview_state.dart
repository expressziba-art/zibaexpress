import 'package:flutter_riverpod/flutter_riverpod.dart';

class PreviewProfile {
  final String name, email, phone;
  const PreviewProfile({
    required this.name,
    required this.email,
    required this.phone,
  });
}

class PreviewAddress {
  final String id, kind, name, phone, city, neighborhood, street;
  final String? zoneId;
  final List<String> extraPhones;
  final String instructions;
  const PreviewAddress({
    required this.id,
    required this.kind,
    required this.name,
    required this.phone,
    required this.city,
    required this.neighborhood,
    required this.street,
    this.zoneId,
    this.extraPhones = const [],
    this.instructions = '',
  });
}

class AccountPreviewData {
  final PreviewProfile profile;
  final List<PreviewAddress> addresses;
  final String? defaultId;
  final bool orderUpdates, offers;
  const AccountPreviewData({
    required this.profile,
    required this.addresses,
    this.defaultId,
    this.orderUpdates = true,
    this.offers = false,
  });
}

final accountPreviewProvider =
    NotifierProvider<AccountPreviewController, AccountPreviewData>(
      AccountPreviewController.new,
    );

class AccountPreviewController extends Notifier<AccountPreviewData> {
  @override
  AccountPreviewData build() => const AccountPreviewData(
    profile: PreviewProfile(
      name: 'Ziba shopper',
      email: 'shopper@example.com',
      phone: '07500000000',
    ),
    addresses: [
      PreviewAddress(
        id: 'sample-home',
        kind: 'homeAddress',
        name: 'Ziba shopper',
        phone: '07500000000',
        city: 'erbil',
        neighborhood: 'Sample neighborhood',
        street: 'Sample street, building 1',
      ),
    ],
    defaultId: 'sample-home',
  );
  Future<void> profile(PreviewProfile value) async =>
      state = AccountPreviewData(
        profile: value,
        addresses: state.addresses,
        defaultId: state.defaultId,
        orderUpdates: state.orderUpdates,
        offers: state.offers,
      );
  Future<void> saveAddress(PreviewAddress value) async {
    final next = [
      for (final a in state.addresses)
        if (a.id != value.id) a,
      value,
    ];
    state = AccountPreviewData(
      profile: state.profile,
      addresses: List.unmodifiable(next),
      defaultId: state.defaultId ?? value.id,
      orderUpdates: state.orderUpdates,
      offers: state.offers,
    );
  }

  Future<void> removeAddress(String id) async {
    final next = state.addresses.where((a) => a.id != id).toList();
    state = AccountPreviewData(
      profile: state.profile,
      addresses: List.unmodifiable(next),
      defaultId: state.defaultId == id
          ? (next.isEmpty ? null : next.first.id)
          : state.defaultId,
      orderUpdates: state.orderUpdates,
      offers: state.offers,
    );
  }

  Future<void> setDefault(String id) async {
    if (!state.addresses.any((a) => a.id == id)) return;
    state = AccountPreviewData(
      profile: state.profile,
      addresses: state.addresses,
      defaultId: id,
      orderUpdates: state.orderUpdates,
      offers: state.offers,
    );
  }

  Future<void> notifications({bool? updates, bool? offers}) async =>
      state = AccountPreviewData(
        profile: state.profile,
        addresses: state.addresses,
        defaultId: state.defaultId,
        orderUpdates: updates ?? state.orderUpdates,
        offers: offers ?? state.offers,
      );
}
