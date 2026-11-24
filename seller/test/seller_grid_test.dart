import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress_sellers/seller_product_preview.dart';
void main(){
 test('Phone grids stay two columns and expand on larger screens',(){
  expect(sellerGridColumns(320),2);
  expect(sellerGridColumns(430),2);
  expect(sellerGridColumns(768),3);
  expect(sellerGridColumns(1024),4);
  expect(sellerGridColumns(1800),6);
 });
}
