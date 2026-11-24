import 'package:flutter/material.dart';

/// Keeps the review action in reach until its inline position is visible.
class CheckoutReviewList extends StatefulWidget {
  const CheckoutReviewList({
    super.key,
    required this.children,
    required this.action,
  });
  final List<Widget> children;
  final Widget action;
  @override
  State<CheckoutReviewList> createState() => _CheckoutReviewListState();
}

class _CheckoutReviewListState extends State<CheckoutReviewList> {
  final scroll = ScrollController();
  bool floating = false;
  void update() {
    if (!mounted || !scroll.hasClients || !scroll.position.hasContentDimensions) {
      return;
    }
    final next = scroll.position.extentAfter > 16;
    if (next != floating) setState(() => floating = next);
  }

  @override
  void initState() {
    super.initState();
    scroll.addListener(update);
    WidgetsBinding.instance.addPostFrameCallback((_) => update());
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (_) {
          WidgetsBinding.instance.addPostFrameCallback((_) => update());
          return false;
        },
        child: Stack(
          children: [
            ListView(
              controller: scroll,
              padding: const EdgeInsets.all(16),
              children: [
                ...widget.children,
                Visibility(
                  visible: !floating,
                  maintainState: true,
                  maintainAnimation: true,
                  maintainSize: true,
                  child: widget.action,
                ),
              ],
            ),
            if (floating)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Material(
                  type: MaterialType.transparency,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      child: widget.action,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
