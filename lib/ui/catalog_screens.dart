import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/deal.dart';
import '../state/deals_provider.dart';
import '../state/exchange_provider.dart';
import '../state/session_provider.dart';
import 'deal_card.dart';
import 'style.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});
  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  bool favorites = false;
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !favorites,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && favorites) setState(() => favorites = false);
    },
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: favorites
                ? FavoritesScreen(
                    onExplore: () => setState(() => favorites = false),
                  )
                : const DealsScreen(),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: panel,
        indicatorColor: line,
        selectedIndex: favorites ? 1 : 0,
        onDestinationSelected: (i) => setState(() => favorites = i == 1),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.local_offer_outlined),
            selectedIcon: Icon(Icons.local_offer_rounded, color: lime),
            label: 'Promoções',
          ),
          NavigationDestination(
            icon: Icon(Icons.star_border_rounded),
            selectedIcon: Icon(Icons.star_rounded, color: lime),
            label: 'Favoritos',
          ),
        ],
      ),
    ),
  );
}

class _CatalogHeader extends StatelessWidget {
  const _CatalogHeader();
  @override
  Widget build(BuildContext context) => BrandBar(
    trailing: IconButton(
      tooltip: 'Sair da conta',
      onPressed: context.read<SessionProvider>().logout,
      icon: const Icon(Icons.logout_rounded, color: muted),
    ),
  );
}

class DealsScreen extends StatefulWidget {
  const DealsScreen({super.key});

  @override
  State<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends State<DealsScreen> {
  late final TextEditingController search;

  @override
  void initState() {
    super.initState();
    search = TextEditingController(text: context.read<DealsProvider>().query);
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> saveStore(String? id) async {
    try {
      await context.read<SessionProvider>().setFavoriteStore(id);
      if (mounted) {
        message(
          context,
          id == null ? 'Loja favorita removida.' : 'Loja favorita salva.',
        );
      }
    } catch (_) {
      if (mounted) message(context, 'Não foi possível salvar a loja favorita.');
    }
  }

  @override
  Widget build(BuildContext context) => Consumer<DealsProvider>(
    builder: (context, catalog, _) {
      final rows = catalog.deals;
      final session = context.watch<SessionProvider>();
      final storeId = catalog.selected;
      final isPreferred = storeId != null && storeId == session.favoriteStoreId;
      return _CatalogList(
        header: [
          const _CatalogHeader(),
          Row(
            children: [
              Expanded(child: Text('Promoções de jogos', style: headline(30))),
              IconButton(
                onPressed: catalog.loading
                    ? null
                    : () {
                        context.read<ExchangeProvider>().refresh();
                        catalog.load(catalog.selected);
                      },
                tooltip: 'Atualizar ofertas',
                icon: const Icon(Icons.refresh_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: search,
            textInputAction: TextInputAction.search,
            onSubmitted: catalog.search,
            decoration: InputDecoration(
              labelText: 'Buscar jogo',
              prefixIcon: IconButton(
                tooltip: 'Buscar pelo nome',
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  catalog.search(search.text);
                },
                icon: const Icon(Icons.search),
              ),
              suffixIcon: catalog.query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpar busca',
                      onPressed: () {
                        search.clear();
                        catalog.search('');
                      },
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final store in [
                  const Store('', 'Todas', true),
                  ...catalog.filters,
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: ChoiceChip(
                      label: Text(store.name),
                      avatar: store.id == session.favoriteStoreId
                          ? Icon(
                              Icons.star,
                              size: 15,
                              color: isPreferred ? ink : lime,
                            )
                          : null,
                      visualDensity: VisualDensity.compact,
                      showCheckmark: false,
                      selected: (catalog.selected ?? '') == store.id,
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: (catalog.selected ?? '') == store.id
                            ? ink
                            : muted,
                      ),
                      selectedColor: lime,
                      backgroundColor: panel,
                      side: const BorderSide(color: line),
                      onSelected: (_) {
                        final id = store.id.isEmpty ? null : store.id;
                        if (id != catalog.selected) catalog.load(id);
                      },
                    ),
                  ),
              ],
            ),
          ),
          if (storeId != null &&
              catalog.filters.any((store) => store.id == storeId))
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: session.savingStore
                    ? null
                    : () => saveStore(isPreferred ? null : storeId),
                icon: Icon(
                  isPreferred ? Icons.star : Icons.star_border,
                  size: 18,
                ),
                label: Text(
                  isPreferred
                      ? 'Remover loja favorita'
                      : 'Salvar como loja favorita',
                ),
              ),
            ),
          const SizedBox(height: 8),
        ],
        count: rows.length,
        itemBuilder: (_, i) =>
            DealCard(deal: rows[i], store: catalog.storeName(rows[i].storeId)),
        status: catalog.loading
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(34),
                  child: CircularProgressIndicator(),
                ),
              )
            : catalog.error != null
            ? _Notice(
                icon: Icons.cloud_off_outlined,
                title: 'Falha ao carregar',
                detail: catalog.error!,
                action: 'Tentar novamente',
                onTap: () => catalog.load(catalog.selected),
              )
            : rows.isEmpty
            ? _Notice(
                icon: Icons.sell_outlined,
                title: catalog.query.isEmpty
                    ? 'Sem ofertas agora'
                    : 'Nenhum jogo encontrado',
                detail: 'Esta consulta não retornou promoções.',
                action: catalog.query.isEmpty
                    ? 'Ver todas as lojas'
                    : 'Limpar busca',
                onTap: () {
                  if (catalog.query.isEmpty) {
                    catalog.load();
                  } else {
                    search.clear();
                    catalog.search('');
                  }
                },
              )
            : null,
      );
    },
  );
}

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, required this.onExplore});
  final VoidCallback onExplore;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  String storeFilter = '';

  @override
  Widget build(BuildContext context) => Consumer<SessionProvider>(
    builder: (_, session, child) {
      final favorites = session.favorites;
      final stores = {
        for (final favorite in favorites) favorite.deal.storeId: favorite.store,
      };
      final selected = stores.containsKey(storeFilter) ? storeFilter : '';
      final rows = selected.isEmpty
          ? favorites
          : favorites.where((item) => item.deal.storeId == selected).toList();
      return _CatalogList(
        header: [
          const _CatalogHeader(),
          Text('Meus favoritos', style: headline(30)),
          const SizedBox(height: 5),
          Text(
            'Coleção de ${session.user?.name ?? ''}',
            style: const TextStyle(color: muted, fontSize: 13),
          ),
          if (stores.length > 1)
            DropdownButton<String>(
              isExpanded: true,
              value: selected,
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('Todas as lojas'),
                ),
                for (final store in stores.entries)
                  DropdownMenuItem(value: store.key, child: Text(store.value)),
              ],
              onChanged: (id) => setState(() => storeFilter = id ?? ''),
            ),
          const SizedBox(height: 15),
        ],
        count: rows.length,
        itemBuilder: (_, i) => DealCard(
          deal: rows[i].deal,
          store: rows[i].store,
          savedAt: rows[i].savedAt,
        ),
        status: rows.isEmpty
            ? _Notice(
                icon: Icons.star_border_rounded,
                title: 'Nenhum favorito ainda',
                detail: 'Toque na estrela de uma oferta para guardá-la aqui.',
                action: 'Explorar promoções',
                onTap: widget.onExplore,
              )
            : null,
      );
    },
  );
}

class _CatalogList extends StatelessWidget {
  const _CatalogList({
    required this.header,
    required this.count,
    required this.itemBuilder,
    this.status,
  });
  final List<Widget> header;
  final int count;
  final IndexedWidgetBuilder itemBuilder;
  final Widget? status;
  @override
  Widget build(BuildContext context) => ListView.builder(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
    itemCount: 1 + (status != null ? 1 : count),
    itemBuilder: (context, index) {
      if (index == 0) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: header,
        );
      }
      if (status != null) return status!;
      return Column(
        children: [
          const Divider(height: 1, color: line),
          itemBuilder(context, index - 1),
        ],
      );
    },
  );
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.detail,
    required this.action,
    required this.onTap,
  });
  final IconData icon;
  final String title, detail, action;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    child: Column(
      children: [
        Icon(icon, color: violet, size: 32),
        const SizedBox(height: 8),
        Text(title, style: headline(24)),
        const SizedBox(height: 5),
        Text(
          detail,
          style: const TextStyle(color: muted),
          textAlign: TextAlign.center,
        ),
        TextButton(onPressed: onTap, child: Text(action)),
      ],
    ),
  );
}
