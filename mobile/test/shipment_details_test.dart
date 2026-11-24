import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/features/shipment_details.dart';
import 'package:zibaexpress/core/strings.dart';
import 'customer_flow_test.dart' show harness;
void main(){for(final l in ['en','ar','ckb']){
 testWidgets('Shipment details fit phone width in $l',(tester)async{
  tester.view.physicalSize=const Size(320,850);tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(harness(Scaffold(body:SingleChildScrollView(child:ShipmentDetails(language:l,order:{'status':'shipped','delivery_details':{'driver_name':'Test Driver','driver_phone':'07501234567','courier':'Test Courier','tracking_number':'ZE-TRACKING-123456789','estimated_date':'2026-11-03','customer_note':'Please keep your phone nearby.'}}))),l));
  await tester.pumpAndSettle();expect(find.text('Test Driver'),findsOneWidget);expect(find.text(tr(l,'estimatedDelivery')),findsOneWidget);
  expect(tester.widget<Text>(find.text('Please keep your phone nearby.')).style?.color,const Color(0xffb42318));expect(tester.takeException(),isNull);
 });
}}
