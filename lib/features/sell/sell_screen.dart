import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../data/exceptions.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

class SellScreen extends ConsumerStatefulWidget {
  const SellScreen({super.key});

  @override
  ConsumerState<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends ConsumerState<SellScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  ListingCategory? _category;
  Condition? _condition;
  File? _photo;
  bool _busy = false;
  String? _photoError;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    setState(() => _photoError = null);
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 1200,
      imageQuality: 70,
    );
    if (!mounted) return;
    if (picked == null) return;
    setState(() {
      _photo = File(picked.path);
      _photoError = null;
    });
  }

  String? _validateTitle(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter a title';
    final length = value.trim().length;
    if (length < 3) return 'Title must be at least 3 characters';
    if (length > 80) return 'Title must be at most 80 characters';
    return null;
  }

  String? _validateDescription(String? value) {
    if (value == null) return null;
    if (value.length > 2000)
      return 'Description must be at most 2000 characters';
    return null;
  }

  String? _validatePrice(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter a price';
    final price = double.tryParse(value.trim());
    if (price == null) return 'Enter a valid price';
    if (price <= 0) return 'Price must be greater than 0';
    return null;
  }

  Future<void> _submit() async {
    final titleError = _validateTitle(_titleController.text);
    final descriptionError = _validateDescription(_descriptionController.text);
    final priceError = _validatePrice(_priceController.text);
    if (titleError != null ||
        descriptionError != null ||
        priceError != null ||
        _category == null ||
        _condition == null ||
        _photo == null) {
      setState(() {
        _photoError = null; // cleared below per field if needed
      });
      return;
    }

    setState(() => _busy = true);
    try {
      final listing = await ref
          .read(listingRepoProvider)
          .create(
            NewListing(
              title: _titleController.text.trim(),
              description: _descriptionController.text.trim(),
              price: double.parse(_priceController.text.trim()),
              category: _category!,
              condition: _condition!,
              imagePath: _photo!.path,
            ),
          );
      ref.invalidate(browseProvider);
      ref.invalidate(myListingsProvider);
      if (!mounted) return;
      context.go('/');
      context.push('/listing/${listing.id}');
    } on BannedException {
      setState(() => _busy = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your account is suspended')),
      );
    } catch (_) {
      setState(() => _busy = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Something went wrong')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final titleError = _validateTitle(_titleController.text);
    final descriptionError = _validateDescription(_descriptionController.text);
    final priceError = _validatePrice(_priceController.text);
    final canSubmit =
        titleError == null &&
        descriptionError == null &&
        priceError == null &&
        _category != null &&
        _condition != null &&
        _photo != null &&
        !_busy;

    return Scaffold(
      appBar: AppBar(title: const Text('Sell')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Create a listing',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'Title',
                hintText: 'What are you selling?',
                errorText: titleError,
                border: const OutlineInputBorder(),
              ),
              maxLength: 80,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: 'Description',
                hintText: 'Tell buyers about the condition and any flaws.',
                errorText: descriptionError,
                border: const OutlineInputBorder(),
              ),
              maxLength: 2000,
              maxLines: 4,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _priceController,
              decoration: InputDecoration(
                labelText: 'Price',
                prefixText: currencySymbol,
                errorText: priceError,
                border: const OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            const Text(
              'Category',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            DropdownButtonFormField<ListingCategory>(
              initialValue: _category,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              items: ListingCategory.values.map((category) {
                return DropdownMenuItem(
                  value: category,
                  child: Text(category.name),
                );
              }).toList(),
              onChanged: (category) => setState(() => _category = category),
            ),
            const SizedBox(height: 16),
            const Text(
              'Condition',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SegmentedButton<Condition>(
              emptySelectionAllowed: true,
              segments: Condition.values.map((condition) {
                return ButtonSegment<Condition>(
                  value: condition,
                  label: Text(_conditionLabel(condition)),
                );
              }).toList(),
              selected: _condition != null ? <Condition>{_condition!} : {},
              onSelectionChanged: (selection) {
                setState(
                  () =>
                      _condition = selection.isEmpty ? null : selection.single,
                );
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Gallery'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Camera'),
                ),
              ],
            ),
            if (_photoError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _photoError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (_photo != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SizedBox(
                  height: 160,
                  width: 160,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(_photo!, fit: BoxFit.cover),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: canSubmit ? _submit : null,
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add),
                label: const Text('Create listing'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _conditionLabel(Condition condition) {
    switch (condition) {
      case Condition.likeNew:
        return 'Like new';
      case Condition.good:
        return 'Good';
      case Condition.fair:
        return 'Fair';
    }
  }
}
