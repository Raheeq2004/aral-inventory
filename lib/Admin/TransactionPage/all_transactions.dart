import 'package:aral_project/Admin/TransactionPage/filter_sheet.dart';
import 'package:aral_project/Admin/components/transactions.dart';
import 'package:aral_project/Admin/providers/filter_provider.dart';
import 'package:aral_project/Admin/providers/transactions_repository.dart';
import 'package:aral_project/SharedComponents/formatters.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// The Transactions tab: search + filter on top, then the list of cards.
///
/// WHAT CHANGED (the page looks the same, it is only on the new theme):
///  * The red count badge on the filter button is now dark (a red badge
///    means "error" in the new colour rules).
///  * The filter chips use the theme's chip style, no hand-made colours.
///  * The search bar is styled once in the theme (`searchBarTheme`).
///  * SPEED: the filtered list is read ONE time per build into `items`.
///    Before, `transactionData.transactions` was read again for the title,
///    the empty check, the item count and for EVERY visible row. That
///    getter copies, filters and sorts the whole list each time it is
///    called, so reading it once per row was wasted work.
class AllTransactionsPage extends StatefulWidget {
  const AllTransactionsPage({super.key});

  @override
  State<AllTransactionsPage> createState() => _AllTransactionsPageState();
}

class _AllTransactionsPageState extends State<AllTransactionsPage> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filterProvider = context.watch<TransactionFilterProvider>();
    final transactionData = context.watch<TransactionData>();

    // Read the filtered + sorted list ONCE (see the SPEED note above).
    final items = transactionData.transactions;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Search bar with the filter button (and its count badge)
        Padding(
          padding: const EdgeInsets.all(AppTheme.spaceLg),
          child: SearchBar(
            controller: _searchController,
            hintText: 'Search product, code or worker',
            leading: const Icon(Icons.search),
            onChanged: (value) {
              context.read<TransactionData>().setSearchQuery(value);
            },
            trailing: [
              if (_searchController.text.isNotEmpty)
                IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    context.read<TransactionData>().setSearchQuery('');
                  },
                ),
              IconButton(
                tooltip: 'Filters',
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (context) => const FilterBottonSheetContent(),
                  ).then((_) => _syncFilters(filterProvider));
                },
                // `Badge` is Flutter's own "little number on an icon".
                // It is hidden while no filter is on.
                icon: Badge(
                  isLabelVisible: filterProvider.activeFiltersCount > 0,
                  backgroundColor: AppTheme.primaryColor,
                  textColor: AppTheme.surfaceColor,
                  label: Text('${filterProvider.activeFiltersCount}'),
                  child: const Icon(Icons.filter_list),
                ),
              ),
            ],
          ),
        ),

        // 2. Active filter chips (only while a filter is on)
        if (filterProvider.hasActiveFilters) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceLg),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (filterProvider.selectedDate != null)
                    _buildActiveChip(filterProvider.selectedDate!, () {
                      filterProvider.setDate(null);
                      _syncFilters(filterProvider);
                    }),
                  if (filterProvider.selectedMovement != null)
                    _buildActiveChip(filterProvider.selectedMovement!, () {
                      filterProvider.setMovement(null);
                      _syncFilters(filterProvider);
                    }),
                  if (filterProvider.selectedWarehouse != null)
                    _buildActiveChip(filterProvider.selectedWarehouse!, () {
                      filterProvider.setWarehouse(null);
                      _syncFilters(filterProvider);
                    }),
                  if (filterProvider.selectedSort != null)
                    _buildActiveChip(filterProvider.selectedSort!, () {
                      filterProvider.setSort(null);
                      _syncFilters(filterProvider);
                    }),
                  if (filterProvider.selectedLength != null)
                    _buildActiveChip(
                      'Length: ${filterProvider.selectedLength}',
                      () {
                        filterProvider.setLength(null);
                        _syncFilters(filterProvider);
                      },
                    ),
                  const SizedBox(width: AppTheme.spaceSm),
                  TextButton(
                    onPressed: () {
                      filterProvider.resetAll();
                      _syncFilters(filterProvider);
                    },
                    child: const Text('Clear all'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppTheme.spaceSm),
        ],

        // 3. Title with the number of results
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceLg),
          child: Text(
            'All Transactions (${items.length})',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: AppTheme.spaceSm),

        // 4. The list (loading / empty / cards)
        Expanded(
          // Spinner only while the list is still empty: loading OLDER
          // transactions keeps the current cards on screen (fix 2.6).
          child: transactionData.isLoading && items.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('No transactions found matching criteria.'),
                      if (transactionData.hasOlder)
                        _OlderTransactionsButton(data: transactionData),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spaceLg,
                  ),
                  // +1 row at the end for the "Show older" button
                  itemCount: items.length + (transactionData.hasOlder ? 1 : 0),
                  itemBuilder: (context, index) => index < items.length
                      ? TransactionsCard(items[index])
                      : _OlderTransactionsButton(data: transactionData),
                ),
        ),
      ],
    );
  }

  void _syncFilters(TransactionFilterProvider filterProvider) {
    context.read<TransactionData>().setFilters(filterProvider.filters);
  }

  /// One removable filter chip. Colours, border and corner radius all come
  /// from `chipTheme` in theme.dart, so nothing is hand-styled here.
  Widget _buildActiveChip(String label, VoidCallback onDeleted) {
    return Padding(
      padding: const EdgeInsets.only(right: AppTheme.spaceSm),
      child: Chip(
        label: Text(label),
        deleteIcon: const Icon(Icons.close, size: AppTheme.iconSm),
        onDeleted: onDeleted,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

/// The last row of the list when older transactions are not loaded yet
/// (fix 2.6: the app first loads only the last 90 days).
class _OlderTransactionsButton extends StatelessWidget {
  const _OlderTransactionsButton({required this.data});

  final TransactionData data;

  @override
  Widget build(BuildContext context) {
    final since = data.loadedSince;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceLg),
      child: Center(
        child: data.isLoading
            ? const SizedBox(
                width: AppTheme.iconMd,
                height: AppTheme.iconMd,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : TextButton.icon(
                onPressed: data.loadAll,
                icon: const Icon(Icons.history_rounded),
                label: Text(
                  since == null
                      ? 'Show older transactions'
                      : 'Show transactions before ${fmtDate(since)}',
                ),
              ),
      ),
    );
  }
}
