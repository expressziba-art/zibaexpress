import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/features/payment_methods.dart';
import 'package:zibaexpress/core/strings.dart';
void main(){
 for(final l in ['en','ar','ckb']){
  testWidgets('Payment availability is clear at 320px in $l',(tester)async{
   tester.view.physicalSize=const Size(320,800);tester.view.devicePixelRatio=1;
   addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:Directionality(textDirection:l=='en'?TextDirection.ltr:TextDirection.rtl,child:SingleChildScrollView(child:Padding(padding:const EdgeInsets.all(16),child:PaymentMethods(language:l)))))));
   await tester.pumpAndSettle();
   expect(find.text(tr(l,'paymentComingSoon')),findsNWidgets(2));
   expect(find.text(tr(l,'cod')),findsOneWidget);
   expect(find.byIcon(Icons.check_circle),findsOneWidget);
   expect(tester.takeException(),isNull);
  });
 }
}
