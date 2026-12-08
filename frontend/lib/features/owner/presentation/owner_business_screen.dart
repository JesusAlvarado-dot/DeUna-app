import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/location/location_service.dart';
import '../../../core/models/models.dart';
import '../../../core/network/deuna_api.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/business_cover.dart';
import '../../../core/widgets/common.dart';
import 'package:image_picker/image_picker.dart';
import '../application/owner_providers.dart';

/// Datos del negocio (descripción, contacto, ubicación) y horario semanal.
class OwnerBusinessScreen extends ConsumerWidget {
  const OwnerBusinessScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(ownerBusinessProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Mi negocio')),
      body: business.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(ownerBusinessProvider)),
        data: (b) => ListView(
          padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
          children: [
            ContentWidth(
              child: _InfoForm(key: ValueKey('info-${b.id}'), business: b),
            ),
            const SizedBox(height: DeunaSpace.xxl),
            ContentWidth(
              child: _HoursEditor(key: ValueKey('hours-${b.id}'), business: b),
            ),
            const SizedBox(height: DeunaSpace.xxl),
            ContentWidth(child: _PhotosEditor(business: b)),
          ],
        ),
      ),
    );
  }
}

class _InfoForm extends ConsumerStatefulWidget {
  const _InfoForm({super.key, required this.business});

  final OwnerBusiness business;

  @override
  ConsumerState<_InfoForm> createState() => _InfoFormState();
}

class _InfoFormState extends ConsumerState<_InfoForm> {
  final _form = GlobalKey<FormState>();
  late final b = widget.business;
  late final _name = TextEditingController(text: b.name);
  late final _description = TextEditingController(text: b.description);
  late final _phone = TextEditingController(text: b.phone);
  late final _address = TextEditingController(text: b.address);
  late final _district = TextEditingController(text: b.district);
  late final _canton = TextEditingController(text: b.canton);
  late final _province = TextEditingController(text: b.province);
  late double _lat = b.latitude;
  late double _lng = b.longitude;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _description, _phone, _address, _district, _canton, _province]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _useMyLocation() async {
    final location = await ref.read(locationServiceProvider).current();
    if (!mounted) return;
    if (!location.isPrecise) {
      showSnack(context, location.reason ?? 'No pudimos obtener tu ubicación.');
      return;
    }
    setState(() {
      _lat = location.latitude;
      _lng = location.longitude;
    });
    showSnack(context, 'Ubicación actualizada. Guardá para aplicarla.');
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(deunaApiProvider).updateOwnerBusiness({
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'phone': _phone.text.trim(),
        'address': _address.text.trim(),
        'district': _district.text.trim(),
        'canton': _canton.text.trim(),
        'province': _province.text.trim(),
        'latitude': _lat,
        'longitude': _lng,
      });
      ref.invalidate(ownerBusinessProvider);
      if (mounted) showSnack(context, 'Datos guardados.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? v) => (v == null || v.trim().isEmpty) ? 'Obligatorio.' : null;
    const gap = SizedBox(height: DeunaSpace.md);
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader('Datos del negocio'),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nombre'),
            validator: required,
          ),
          gap,
          TextFormField(
            controller: _description,
            maxLines: 3,
            maxLength: 2000,
            decoration: const InputDecoration(labelText: 'Descripción'),
          ),
          gap,
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Teléfono'),
          ),
          gap,
          TextFormField(
            controller: _address,
            decoration: const InputDecoration(labelText: 'Dirección (señas)'),
            validator: required,
          ),
          gap,
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _district,
                  decoration: const InputDecoration(labelText: 'Distrito'),
                ),
              ),
              const SizedBox(width: DeunaSpace.md),
              Expanded(
                child: TextFormField(
                  controller: _canton,
                  decoration: const InputDecoration(labelText: 'Cantón'),
                ),
              ),
            ],
          ),
          gap,
          TextFormField(
            controller: _province,
            decoration: const InputDecoration(labelText: 'Provincia'),
          ),
          gap,
          Card(
            child: ListTile(
              leading: const Icon(Icons.place_outlined),
              title: const Text('Ubicación en el mapa'),
              subtitle: Text('${_lat.toStringAsFixed(5)}, ${_lng.toStringAsFixed(5)}'),
              trailing: TextButton(
                onPressed: _useMyLocation,
                child: const Text('Usar mi ubicación'),
              ),
            ),
          ),
          const SizedBox(height: DeunaSpace.lg),
          FilledButton(onPressed: _busy ? null : _save, child: const Text('Guardar datos')),
        ],
      ),
    );
  }
}

class _DayRow {
  _DayRow({required this.open, required this.openMinute, required this.closeMinute});

  bool open;
  int openMinute;
  int closeMinute;
}

class _HoursEditor extends ConsumerStatefulWidget {
  const _HoursEditor({super.key, required this.business});

  final OwnerBusiness business;

  @override
  ConsumerState<_HoursEditor> createState() => _HoursEditorState();
}

class _HoursEditorState extends ConsumerState<_HoursEditor> {
  late final List<_DayRow> _days = [
    for (var day = 1; day <= 7; day++)
      () {
        final h = widget.business.hours.where((h) => h.dayOfWeek == day).firstOrNull;
        return _DayRow(
          open: h != null,
          openMinute: h?.openMinute ?? 9 * 60,
          closeMinute: h?.closeMinute ?? 19 * 60,
        );
      }(),
  ];
  bool _busy = false;

  Future<void> _pick(int index, bool opening) async {
    final row = _days[index];
    final current = opening ? row.openMinute : row.closeMinute;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (current ~/ 60) % 24, minute: current % 60),
      helpText: opening ? 'Hora de apertura' : 'Hora de cierre',
    );
    if (picked == null) return;
    setState(() {
      final minutes = picked.hour * 60 + picked.minute;
      if (opening) {
        row.openMinute = minutes;
      } else {
        row.closeMinute = minutes == 0 ? 1440 : minutes;
      }
    });
  }

  Future<void> _save() async {
    for (final (i, row) in _days.indexed) {
      if (row.open && row.closeMinute <= row.openMinute) {
        showSnack(
          context,
          '${capitalize(weekdayName(i + 1))}: el cierre debe ser después de la apertura.',
        );
        return;
      }
    }
    setState(() => _busy = true);
    try {
      await ref.read(deunaApiProvider).replaceHours([
        for (final (i, row) in _days.indexed)
          if (row.open)
            OpeningHours(
              dayOfWeek: i + 1,
              openMinute: row.openMinute,
              closeMinute: row.closeMinute,
            ),
      ]);
      ref.invalidate(ownerBusinessProvider);
      if (mounted) showSnack(context, 'Horario guardado.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Horario de atención'),
        Card(
          child: Column(
            children: [
              for (final (i, row) in _days.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  child: Row(
                    children: [
                      Switch(value: row.open, onChanged: (v) => setState(() => row.open = v)),
                      SizedBox(
                        width: 92,
                        child: Text(capitalize(weekdayName(i + 1)), style: text.titleSmall),
                      ),
                      Expanded(
                        child: row.open
                            ? Wrap(
                                alignment: WrapAlignment.end,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  TextButton(
                                    onPressed: () => _pick(i, true),
                                    child: Text(formatMinuteOfDay(row.openMinute)),
                                  ),
                                  const Text('–'),
                                  TextButton(
                                    onPressed: () => _pick(i, false),
                                    child: Text(formatMinuteOfDay(row.closeMinute)),
                                  ),
                                ],
                              )
                            : Align(
                                alignment: Alignment.centerRight,
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: Text('Cerrado', style: text.bodyMedium),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: DeunaSpace.lg),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('Guardar horario')),
      ],
    );
  }
}

/// Fotos del negocio: subir (JPG, PNG o WebP de hasta 5 MB) y borrar.
class _PhotosEditor extends ConsumerStatefulWidget {
  const _PhotosEditor({required this.business});

  final OwnerBusiness business;

  @override
  ConsumerState<_PhotosEditor> createState() => _PhotosEditorState();
}

class _PhotosEditorState extends ConsumerState<_PhotosEditor> {
  static const _max = 10;
  bool _busy = false;

  Future<void> _upload() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2000,
      imageQuality: 85,
    );
    if (file == null || !mounted) return;
    final caption = await showDialog<String>(
      context: context,
      builder: (context) {
        final controller = TextEditingController(text: 'Foto');
        return AlertDialog(
          title: const Text('Descripción de la foto'),
          content: TextField(
            controller: controller,
            maxLength: 120,
            decoration: const InputDecoration(hintText: 'Fachada, sillones, un fade…'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Subir'),
            ),
          ],
        );
      },
    );
    if (caption == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final bytes = await file.readAsBytes();
      await ref.read(deunaApiProvider).uploadPhoto(bytes, file.name, caption);
      ref.invalidate(ownerBusinessProvider);
      if (mounted) showSnack(context, 'Foto subida.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Photo photo) async {
    final ok = await confirmDialog(
      context,
      title: '¿Borrar esta foto?',
      message: 'Deja de verse en tu perfil de DEUNA.',
      confirmLabel: 'Borrar',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(deunaApiProvider).deletePhoto(photo.id);
      ref.invalidate(ownerBusinessProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.business;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Fotos',
          trailing: FilledButton.tonalIcon(
            onPressed: _busy || b.photos.length >= _max ? null : _upload,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('Subir'),
          ),
        ),
        Text(
          'Las fotos reales son lo que más ayuda a que te elijan. Hasta $_max fotos, JPG, PNG o '
          'WebP de hasta 5 MB.',
          style: text.bodySmall,
        ),
        const SizedBox(height: DeunaSpace.md),
        Wrap(
          spacing: DeunaSpace.sm,
          runSpacing: DeunaSpace.sm,
          children: [
            for (final photo in b.photos)
              SizedBox(
                width: 150,
                height: 110,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(DeunaRadius.md),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      BusinessCover(
                        name: b.name,
                        accentHue: b.accentHue,
                        imageUrl: photo.url,
                        caption: photo.url == null ? '${photo.caption} · ejemplo' : photo.caption,
                        compact: true,
                        icon: b.terms.icon,
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: IconButton.filledTonal(
                          tooltip: 'Borrar foto',
                          iconSize: 18,
                          onPressed: () => _delete(photo),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
