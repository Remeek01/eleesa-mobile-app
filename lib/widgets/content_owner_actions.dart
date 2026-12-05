import 'package:flutter/material.dart';

class ContentOwnerActions extends StatelessWidget {
  final bool canManage;
  final String itemLabel;
  final Color iconColor;
  final VoidCallback onEdit;
  final Future<void> Function() onDelete;

  const ContentOwnerActions({
    super.key,
    required this.canManage,
    required this.itemLabel,
    required this.iconColor,
    required this.onEdit,
    required this.onDelete,
  });

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete $itemLabel?'),
        content: Text(
          'This $itemLabel will be permanently removed for everyone. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await onDelete();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!canManage) return const SizedBox.shrink();

    return PopupMenuButton<String>(
      icon: Icon(Icons.more_vert_rounded, color: iconColor, size: 20),
      onSelected: (value) async {
        if (value == 'edit') {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) onEdit();
          });
        } else if (value == 'delete') {
          await _confirmDelete(context);
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 18),
              SizedBox(width: 10),
              Text('Edit'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
              SizedBox(width: 10),
              Text('Delete', style: TextStyle(color: Colors.redAccent)),
            ],
          ),
        ),
      ],
    );
  }
}