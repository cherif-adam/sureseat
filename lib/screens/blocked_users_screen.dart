import 'package:flutter/material.dart';

import '../core/error_messages.dart';
import '../core/formatters.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../services/trust_service.dart';
import '../widgets/state_views.dart';

/// Profile → Settings → Blocked users: who the user blocked, with Unblock.
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key, this.service});

  final TrustService? service;

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  late final TrustService _trust = widget.service ?? TrustService();
  List<BlockedUser> _users = const [];
  final Set<String> _busy = {};
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final users = await _trust.blockedUsers();
      if (mounted) {
        setState(() {
          _users = users;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _unblock(BlockedUser user) async {
    final loc = AppLocalizations.of(context);
    setState(() => _busy.add(user.id));
    try {
      await _trust.unblock(user.id);
      if (!mounted) return;
      setState(
        () => _users = [
          for (final u in _users)
            if (u.id != user.id) u,
        ],
      );
      AppSnackbar.success(context, loc.unblockDone);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, errorMessage(loc, e));
    } finally {
      if (mounted) setState(() => _busy.remove(user.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppTopBar(title: loc.blockedUsersTitle),
      body: ListStateView(
        loading: _loading,
        error: _error,
        isEmpty: _users.isEmpty,
        onRefresh: _load,
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        skeletonItemHeight: AppSpace.s56,
        empty: StateView.empty(
          icon: Icons.block,
          title: loc.blockedEmptyTitle,
          message: loc.blockedEmptyBody,
        ),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          children: [
            AppNotice(message: loc.blockedUsersIntro),
            const SizedBox(height: AppSpace.s16),
            AppCard(
              padding: EdgeInsetsDirectional.zero,
              child: Column(
                children: [
                  for (final (i, user) in _users.indexed) ...[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        indent: AppSpace.s16 + AppSpace.s40 + AppSpace.s12,
                      ),
                    AppListRow(
                      key: ValueKey('blocked_${user.id}'),
                      leading: AppAvatar(
                        name: user.name.isEmpty ? '?' : user.name,
                        size: AppSpace.s40,
                        imageUrl: user.avatarUrl,
                      ),
                      title: user.name.isEmpty ? loc.deletedAccount : user.name,
                      subtitle: user.since == null
                          ? null
                          : loc.blockedSince(
                              Formats.of(context).rideDate(user.since!),
                            ),
                      trailing: AppButton.text(
                        key: ValueKey('unblock_${user.id}'),
                        label: loc.unblockAction,
                        loading: _busy.contains(user.id),
                        onPressed: _busy.contains(user.id)
                            ? null
                            : () => _unblock(user),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
