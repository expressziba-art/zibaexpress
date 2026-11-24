import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zibaexpress/core/store.dart';
import 'package:zibaexpress/features/order_details.dart';
import 'storefront_test.dart' show TestLocale;
void main(){
 testWidgets('Opening an order shows only that order and loads updated store note',(tester)async{
  String? requested;
  final router=GoRouter(initialLocation:'/order/order-2',routes:[GoRoute(path:'/order/:id',builder:(c,s)=>CustomerOrderScreen(id:s.pathParameters['id']!))]);
  addTearDown(router.dispose);
  await tester.pumpWidget(ProviderScope(overrides:[localeProvider.overrideWith(TestLocale.new),customerOrderProvider.overrideWith((ref,id)async{requested=id;return <String,dynamic>{'id':id,'number':2,'status':'returned','total':1000,'return_requests':{'status':'approved','reason':'Not suitable','customer_note':'Collection tomorrow'}};})],child:MaterialApp.router(routerConfig:router)));
  await tester.pumpAndSettle();
  expect(requested,'order-2');expect(find.text('#ZE-2'),findsOneWidget);expect(find.text('#ZE-1'),findsNothing);
  await tester.drag(find.byType(ListView).first,const Offset(0,-1000));await tester.pumpAndSettle();
  final text=tester.widget<Text>(find.text('Collection tomorrow'));
  expect(text.style?.color,const Color(0xffb42318));
  expect(tester.takeException(),isNull);
 });
}
