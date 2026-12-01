import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/validators/validators.dart';
import '../../../models/category_model.dart';
import '../../../models/content_status.dart';
import '../../../providers/category_provider.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/loading_widget.dart';

class CategoryManagementScreen extends StatefulWidget {
  const CategoryManagementScreen({super.key});

  @override
  State<CategoryManagementScreen> createState() =>
      _CategoryManagementScreenState();
}

class _CategoryManagementScreenState extends State<CategoryManagementScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CategoryProvider>().loadCategories(activeOnly: false);
    });
  }

  void _showCategoryDialog([CategoryModel? category]) {
    final isEditing = category != null;
    final nameController = TextEditingController(text: category?.name ?? '');
    final descController = TextEditingController(text: category?.description ?? '');
    final iconController = TextEditingController(text: category?.iconName ?? 'folder');
    final orderController =
        TextEditingController(text: (category?.order ?? 1).toString());
    var status = category?.status ?? ContentStatus.active;

    final formKey = GlobalKey<FormState>();

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEditing ? 'Edit Category' : 'Add Category'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Category Name',
                      hintText: 'e.g. Numerical Ability',
                    ),
                    validator: Validators.categoryName,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: descController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      hintText: 'Short summary of this topic',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: iconController,
                    decoration: const InputDecoration(
                      labelText: 'Icon Name',
                      hintText: 'e.g. calculator, book, gavel',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: orderController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Display Order',
                      hintText: '1, 2, 3...',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Required';
                      final num = int.tryParse(v);
                      if (num == null || num < 0) return 'Must be a valid positive number';
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      const Text('Status:'),
                      const SizedBox(width: AppSpacing.md),
                      ChoiceChip(
                        label: const Text('Active'),
                        selected: status == ContentStatus.active,
                        onSelected: (selected) {
                          if (selected) {
                            setDialogState(() => status = ContentStatus.active);
                          }
                        },
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      ChoiceChip(
                        label: const Text('Inactive'),
                        selected: status == ContentStatus.inactive,
                        onSelected: (selected) {
                          if (selected) {
                            setDialogState(() => status = ContentStatus.inactive);
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final name = nameController.text.trim();
                final catId = category?.id ?? name;

                final updated = CategoryModel(
                  id: catId,
                  name: name,
                  description: descController.text.trim(),
                  iconName: iconController.text.trim(),
                  order: int.tryParse(orderController.text) ?? 1,
                  status: status,
                  createdAt: category?.createdAt ?? DateTime.now(),
                  updatedAt: DateTime.now(),
                );

                final provider = context.read<CategoryProvider>();
                final nav = Navigator.of(dialogCtx);
                final messenger = ScaffoldMessenger.of(context);
                final errorColor = Theme.of(context).colorScheme.error;

                final success = await provider.saveCategory(updated);
                nav.pop();
                if (success) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        isEditing
                            ? 'Category updated successfully.'
                            : 'Category created successfully.',
                      ),
                    ),
                  );
                } else if (provider.errorMessage != null) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(provider.errorMessage!),
                      backgroundColor: errorColor,
                    ),
                  );
                }
              },
              child: Text(isEditing ? 'Save Changes' : 'Create'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(CategoryModel category) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Category?'),
        content: Text(
          'Are you sure you want to delete "${category.name}"? Questions under this category must be reassigned first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () async {
              final nav = Navigator.of(ctx);
              final provider = context.read<CategoryProvider>();
              final messenger = ScaffoldMessenger.of(context);
              final errorColor = Theme.of(context).colorScheme.error;
              nav.pop();

              final success = await provider.deleteCategory(category.id);
              if (success) {
                messenger.showSnackBar(
                  const SnackBar(content: Text('Category deleted.')),
                );
              } else if (provider.errorMessage != null) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(provider.errorMessage!),
                    backgroundColor: errorColor,
                  ),
                );
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Categories'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCategoryDialog(),
        icon: const Icon(Icons.add),
        label: const Text('New Category'),
      ),
      body: Consumer<CategoryProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading && provider.categories.isEmpty) {
            return const LoadingWidget(message: 'Loading categories...');
          }

          if (provider.errorMessage != null && provider.categories.isEmpty) {
            return EmptyState(
              icon: Icons.error_outline,
              message: provider.errorMessage!,
              action: FilledButton(
                onPressed: () => provider.loadCategories(activeOnly: false),
                child: const Text('Retry'),
              ),
            );
          }

          if (provider.categories.isEmpty) {
            return EmptyState(
              icon: Icons.category_outlined,
              message: 'No categories created yet.',
              action: FilledButton.icon(
                onPressed: () => _showCategoryDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Add Category'),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => provider.loadCategories(activeOnly: false),
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: provider.categories.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.xs),
              itemBuilder: (context, index) {
                final category = provider.categories[index];
                final theme = Theme.of(context);
                final activeColor = AppColors.correct(context);
                final inactiveColor = theme.colorScheme.error;

                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: category.isActive
                          ? theme.colorScheme.primary.withAlpha(30)
                          : theme.disabledColor.withAlpha(30),
                      child: Icon(
                        category.isActive ? Icons.category : Icons.category_outlined,
                        color: category.isActive
                            ? theme.colorScheme.primary
                            : theme.disabledColor,
                      ),
                    ),
                    title: Row(
                      children: [
                        Text(
                          category.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: category.isActive
                                ? activeColor.withAlpha(30)
                                : inactiveColor.withAlpha(30),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            category.isActive ? 'Active' : 'Inactive',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: category.isActive ? activeColor : inactiveColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text(
                      category.description.isNotEmpty
                          ? category.description
                          : 'Order: ${category.order}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          tooltip: 'Edit',
                          onPressed: () => _showCategoryDialog(category),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Delete',
                          onPressed: () => _confirmDelete(category),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
