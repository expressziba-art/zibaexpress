import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress_sellers/seller_pickup_reminders.dart';
void main(){
 test('pickup reminders use actual schedule and collected state',(){
 final now=DateTime.utc(2026,11,19,12);
 expect(pickupStage({'scheduled_at':null},now),'waiting');
 expect(pickupStage({'scheduled_at':'2026-11-19T14:00:00+03:00'},now),'overdue');
 expect(pickupStage({'scheduled_at':'2026-11-19T16:00:00+03:00'},now),'scheduled');
 expect(pickupStage({'scheduled_at':'2026-11-18T12:00:00Z','collected_at':'2026-11-18T13:00:00Z'},now),'collected');
 expect(pickupStage({'scheduled_at':'invalid'},now),'waiting');
 });
}
