import 'package:flutter/material.dart';

import '../background.dart';
import '../models/app_user.dart';
import '../models/item.dart';
import '../services/item_service.dart';
import '../services/match_watcher.dart';
import '../services/search_history.dart';
import '../theme.dart';
import '../widgets/ai_widgets.dart';
import '../widgets/animations.dart';
import '../widgets/app_menu.dart';
import '../widgets/notification_prompt.dart';
import '../widgets/glass.dart';
import '../widgets/item_card.dart';
import '../widgets/item_list.dart';
import 'item_form.dart';
import '../services/update_service.dart';

class UserHome extends StatefulWidget {
  const UserHome({super.key, required this.user});
  final AppUser user;

  @override
  State<UserHome> createState() => _UserHomeState();
}

class _UserHomeState extends State<UserHome> {
  int _tab = 0;
  late final _myItems = ItemService.instance.itemsOf(widget.user.uid);
  late final _allItems = ItemService.instance.allItems();
  late final _history = SearchHistory(widget.user.uid);

  @override
  void initState() {
    super.initState();
    _startWatching();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // One prompt at a time: the update sheet first, then the notification note.
      await UpdateService.checkAndPrompt(context);
      if (mounted) await askForNotifications(context);
    });
  }

  /// Notification permission, the periodic background job, and a first check now.
  Future<void> _startWatching() async {
    await scheduleBackgroundChecks();
    await MatchWatcher.run();
  }

  /// Progress of a found item, without revealing who claimed it.
  Widget? _claimFooter(Item item) {
    if (item.isLost) return null;
    final (icon, text, color) = switch (item.claimStatus) {
      'claimed' => ('🎉', 'Claimed by its owner. Thank you for handing it in!', foundColor),
      'review' => ('⏳', 'Someone claimed this item. The admin is verifying it.', context.aiText),
      _ when item.isProtected => (
        '🛡',
        'Protected: AI and the admin check anyone who claims this item.',
        context.aiText,
      ),
      _ => (null, null, null),
    };
    if (text == null) return null;
    return Text('$icon $text', style: TextStyle(color: color, fontSize: 13));
  }

  Future<void> _delete(String id) async {
    if (!await confirmDialog(context, 'Delete this item?')) return;
    await ItemService.instance.delete(id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Item deleted.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        appBar: AppBar(
          title: const Text('MyRecover'),
          actions: [
            Center(
              child: Text(
                widget.user.username,
                style: TextStyle(color: context.mutedText, fontWeight: FontWeight.w500),
              ),
            ),
            AppMenu(user: widget.user),
          ],
        ),
        body: FadeIndexedStack(
          index: _tab,
          onSwipe: (i) => setState(() => _tab = i),
          children: [
            FilteredItemList(
              stream: _myItems,
              emptyText: "You haven't reported any items yet",
              empty: _NoReportsYet(onReport: () => setState(() => _tab = 2)),
              itemBuilder: (context, item) => ItemCard(
                item: item,
                showLocation: true, // their own report
                footer: _claimFooter(item),
                actions: [
                  TextButton.icon(
                    onPressed: () => showMatches(context, item, widget.user),
                    style: TextButton.styleFrom(foregroundColor: context.aiText),
                    icon: const Icon(Icons.auto_awesome, size: 18),
                    label: Text(item.isLost ? 'Find matches' : 'Find owner'),
                  ),
                  TextButton.icon(
                    onPressed: () => _delete(item.id),
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Delete'),
                  ),
                ],
              ),
            ),
            FilteredItemList(
              stream: _allItems,
              emptyText: 'No items to discover',
              history: _history,
              aiSearch: true,
              itemBuilder: (context, item) => ItemCard(
                item: item,
                actions: [if (item.userId != widget.user.uid) contactAction(context, item, widget.user)],
              ),
            ),
            ItemForm(
              user: widget.user,
              onSaved: () {
                setState(() => _tab = 0);
                MatchWatcher.run();
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Item reported successfully!')));
              },
            ),
          ],
        ),
        bottomNavigationBar: GlassNavBar(
          index: _tab,
          onTap: (i) => setState(() => _tab = i),
          items: const [
            GlassNavItem(icon: Icon(Icons.inventory_2_outlined), label: 'My Items'),
            GlassNavItem(icon: Icon(Icons.explore_outlined), label: 'Discover'),
            GlassNavItem(icon: Icon(Icons.add_circle_outline), label: 'Report'),
          ],
        ),
      ),
    );
  }
}

/// What a new user sees in My Items: what the tab is for and how to start.
class _NoReportsYet extends StatelessWidget {
  const _NoReportsYet({required this.onReport});
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, GlassNavBar.clearance),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(color: context.brandText.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Icon(Icons.inventory_2_outlined, size: 40, color: context.brandText),
            ),
            const SizedBox(height: 20),
            Text(
              'Nothing reported yet',
              textAlign: TextAlign.center,
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Lost something, or found something on campus? Report it here and AI will look for a match for you.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.mutedText, height: 1.4),
            ),
            const SizedBox(height: 24),
            PressScale(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(220, 50)),
                onPressed: onReport,
                icon: const Icon(Icons.add_circle_outline),
                label: const Text('Report an item'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
