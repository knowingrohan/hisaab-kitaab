import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/core/models/customer.dart';
import 'package:hisaab_kitaab/core/models/society.dart';
import 'package:hisaab_kitaab/core/repositories/config_repository.dart';
import 'package:hisaab_kitaab/core/theme/app_colors.dart';
import 'package:hisaab_kitaab/features/home/ledger_view.dart';
import 'package:hisaab_kitaab/features/home/presentation/widgets/add_customer_sheet.dart';
import 'package:hisaab_kitaab/features/home/presentation/widgets/customer_card.dart';
import 'package:hisaab_kitaab/features/home/presentation/widgets/home_filter_bar.dart';
import 'package:hisaab_kitaab/features/home/presentation/widgets/home_header.dart';
import 'package:hisaab_kitaab/features/home/providers/home_providers.dart';

const _minHeightForPinnedHeader = 560.0;

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _searchQuery = '';
  String? _selectedSocietyId;
  LedgerFilter _ledgerFilter = LedgerFilter.all;
  LedgerSort _ledgerSort = LedgerSort.recent;
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<CustomerWithBalance> _customersInSociety(
    List<CustomerWithBalance> customers,
    UserRole? role,
  ) {
    final societyId = role is StaffRole ? role.societyId : _selectedSocietyId;
    if (role is StaffRole && societyId == null) return const [];
    if (societyId == null) return customers;
    return customers
        .where((customer) => customer.societyId == societyId)
        .toList();
  }

  /// Staff only ever see their own society.
  List<Society> _visibleSocieties(List<Society> societies, UserRole? role) =>
      role is StaffRole
      ? societies.where((s) => s.id == role.societyId).toList()
      : societies;

  void _showAddCustomer() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useRootNavigator: true,
      builder: (_) => const AddCustomerSheet(),
    );
  }

  bool _canAddCustomer(UserRole? role) {
    return switch (role) {
      AdminRole() => true,
      StaffRole(:final permissions) => permissions['add_customers'] == true,
      _ => false,
    };
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider).valueOrNull;
    final customersAsync = ref.watch(customersWithBalanceProvider);
    final societies = ref.watch(societiesProvider).valueOrNull ?? [];
    final alertThreshold = ref.watch(alertThresholdProvider);
    final overdueCount = ref.watch(overdueCountProvider);
    final role = ref.watch(currentRoleProvider);

    final businessName = config?.businessName ?? 'Santhe Ledger';
    final customersInSociety = _customersInSociety(
      customersAsync.valueOrNull ?? const [],
      role,
    );

    final header = HomeHeader(
      businessName: businessName,
      role: role,
      totals: customersAsync.hasValue ? ledgerTotals(customersInSociety) : null,
      overdueCount: overdueCount,
      onReports: () => context.push('/report'),
      onOverdue: () => context.push('/reminders'),
      onSettings: () => context.push('/settings'),
      onSignOut: () => ref.read(authProvider.notifier).signOut(),
    );

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: LayoutBuilder(
        builder: (context, constraints) => CustomScrollView(
          slivers: [
            // With the keyboard open or in landscape a pinned header would leave
            // no room for the list, so there it scrolls away.
            if (constraints.maxHeight >= _minHeightForPinnedHeader)
              PinnedHeaderSliver(child: header)
            else
              SliverToBoxAdapter(child: header),
            PinnedHeaderSliver(
              child: HomeFilterBar(
                searchController: _searchCtrl,
                onSearchChanged: (v) => setState(() => _searchQuery = v.trim()),
                filter: _ledgerFilter,
                onFilterChanged: (value) =>
                    setState(() => _ledgerFilter = value),
                sort: _ledgerSort,
                onSortChanged: (value) => setState(() => _ledgerSort = value),
                societies: _visibleSocieties(societies, role),
                selectedSocietyId: role is StaffRole
                    ? role.societyId
                    : _selectedSocietyId,
                onSocietyChanged: role is StaffRole
                    ? null
                    : (id) => setState(() => _selectedSocietyId = id),
              ),
            ),

            // ── Customer List ─────────────────────────────────────────────────
            customersAsync.when(
              loading: () => const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) =>
                  SliverFillRemaining(child: Center(child: Text('Error: $e'))),
              data: (customers) {
                final filtered = applyLedgerView(
                  customersInSociety,
                  filter: _ledgerFilter,
                  sort: _ledgerSort,
                  query: _searchQuery,
                );
                if (filtered.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: _EmptyState(
                      isNoCustomers: customers.isEmpty,
                      hasCustomersInSociety: customersInSociety.isNotEmpty,
                      searchQuery: _searchQuery,
                    ),
                  );
                }
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  sliver: SliverList.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (_, i) => CustomerCard(
                      key: ValueKey(filtered[i].id),
                      customer: filtered[i],
                      alertThreshold: alertThreshold,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
      floatingActionButton: _canAddCustomer(role)
          ? FloatingActionButton.extended(
              onPressed: _showAddCustomer,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.person_add_outlined),
              label: const Text(
                'Add Customer',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.isNoCustomers,
    required this.hasCustomersInSociety,
    required this.searchQuery,
  });

  final bool isNoCustomers;
  final bool hasCustomersInSociety;
  final String searchQuery;

  @override
  Widget build(BuildContext context) {
    final isSearching = searchQuery.isNotEmpty;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSearching ? Icons.search_off : Icons.people_outline,
              size: 56,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 16),
            Text(
              isSearching
                  ? 'No results for "$searchQuery"'
                  : isNoCustomers
                  ? 'No customers yet'
                  : hasCustomersInSociety
                  ? 'No customers match this balance filter'
                  : 'No customers in this society',
              style: const TextStyle(
                color: AppColors.textSub,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (!isSearching && isNoCustomers) ...[
              const SizedBox(height: 8),
              const Text(
                'Tap "Add Customer" to get started',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
