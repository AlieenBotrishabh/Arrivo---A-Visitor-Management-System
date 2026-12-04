import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../services/api.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/avatar.dart';
import '../widgets/motion.dart';
import '../widgets/section.dart';

/// A QR pass the server accepted: its code and what /reception/checkin/lookup sent back.
class PassFound {
  PassFound(this.token, Map<String, dynamic> data)
      : visit = Visit.fromJson(data['visit']),
        last = data['last_verification'] == null ? null : Verification.fromJson(data['last_verification']);

  final String token;
  final Visit visit;
  final Verification? last; // the same visitor's previous check-in
}

/// Government IDs accepted at reception, with an example number.
const _idTypes = {
  'AADHAAR': ('Aadhaar', '1234 5678 9012'),
  'PAN': ('PAN card', 'ABCDE1234F'),
  'PASSPORT': ('Passport', 'N1234567'),
  'DRIVING_LICENCE': ('Driving licence', 'MH1220110012345'),
  'VOTER_ID': ('Voter ID', 'ABC1234567'),
  'OTHER': ('Other government ID', ''),
};

/// Steps 2 and 3 of check-in: the visitor's government ID and a live photo.
/// Sends POST /api/reception/checkin and returns its message.
class VerifyScreen extends StatefulWidget {
  const VerifyScreen({super.key, required this.pass});

  final PassFound pass;

  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  final _shakeKey = GlobalKey<ShakeState>();
  final _idNumber = TextEditingController();
  late String _idType = widget.pass.last?.idType ?? 'AADHAAR';
  Uint8List? _photo;
  Uint8List? _idPhoto;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _idNumber.addListener(() => setState(() {})); // updates the step chips
  }

  @override
  void dispose() {
    _idNumber.dispose();
    super.dispose();
  }

  /// Opens the camera (or the gallery) and returns a small JPEG.
  Future<Uint8List?> _pick(ImageSource source, CameraDevice camera) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        preferredCameraDevice: camera,
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 80,
      );
      return await file?.readAsBytes();
    } catch (_) {
      setState(() => _error = 'Camera not available. Choose a photo from the gallery instead.');
      return null;
    }
  }

  Future<void> _submit() async {
    final photo = _photo;
    String? problem;
    if (_idNumber.text.trim().isEmpty) problem = 'Please enter the ID number.';
    if (photo == null) problem ??= "Please take the visitor's photo.";
    if (problem != null || photo == null) {
      setState(() => _error = problem);
      _shakeKey.currentState?.shake();
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await Api.post('/reception/checkin', {
        'qr_token': widget.pass.token,
        'id_type': _idType,
        'id_number': _idNumber.text.trim(),
        'visitor_photo': base64Encode(photo),
        'id_photo': _idPhoto == null ? '' : base64Encode(_idPhoto!),
      });
      if (mounted) Navigator.pop(context, result['message'] as String);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message; // e.g. "That Aadhaar number isn't valid."
        _busy = false;
      });
      _shakeKey.currentState?.shake();
    }
  }

  @override
  Widget build(BuildContext context) {
    final visit = widget.pass.visit;
    final last = widget.pass.last;
    final example = _idTypes[_idType]!.$2;

    return Scaffold(
      appBar: AppBar(title: const Text('Verify and check in')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          const _Step(icon: Icons.qr_code_2_rounded, label: 'QR pass', done: true),
          _Step(icon: Icons.badge_outlined, label: 'Government ID', done: _idNumber.text.trim().isNotEmpty),
          _Step(icon: Icons.face_outlined, label: 'Live photo', done: _photo != null),
        ]),
        const SizedBox(height: 16),

        // Who is checking in
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(visit.visitorName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text(
              [visit.visitorCompany, visit.visitorPhone].where((s) => s.isNotEmpty).join(' · '),
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 8),
            Text('Host: ${visit.host.fullName} · ${formatTime(visit.expectedArrival)}'
                '${visit.meetingRoom == null ? '' : ' · ${visit.meetingRoom}'}'),
            Text(visit.purpose, style: const TextStyle(color: AppColors.muted)),
          ]),
        ),

        if (last != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(children: [
              VisitorPhoto(name: visit.visitorName, photoUrl: last.photoUrl, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Seen before on ${formatDateTime(last.verifiedAt)} with ${last.idLabel} ${last.idNumber}. '
                  'Compare the face and ID with last time.',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ]),
          ),
        ],

        const SizedBox(height: 16),

        // Step 2: government ID
        const _Label(icon: Icons.badge_outlined, text: 'Government ID'),
        DropdownButtonFormField<String>(
          initialValue: _idType,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'ID type', prefixIcon: Icon(Icons.credit_card_outlined)),
          items: [
            for (final entry in _idTypes.entries) DropdownMenuItem(value: entry.key, child: Text(entry.value.$1)),
          ],
          onChanged: (value) => setState(() => _idType = value!),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _idNumber,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: 'ID number',
            hintText: example.isEmpty ? null : 'e.g. $example',
            prefixIcon: const Icon(Icons.pin_outlined),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 8, 4, 12),
          child: Text(
            'Check the photo on the ID against the visitor. Only the last 4 characters are saved.',
            style: TextStyle(color: AppColors.muted, fontSize: 12.5),
          ),
        ),
        _PhotoBox(
          label: 'Photo of the ID',
          hint: 'optional',
          bytes: _idPhoto,
          height: 150,
          onCamera: () async => _setIdPhoto(await _pick(ImageSource.camera, CameraDevice.rear)),
          onGallery: () async => _setIdPhoto(await _pick(ImageSource.gallery, CameraDevice.rear)),
          onRemove: () => setState(() => _idPhoto = null),
        ),

        // Step 3: live photo
        const SizedBox(height: 20),
        const _Label(icon: Icons.face_outlined, text: "Visitor's photo"),
        _PhotoBox(
          label: 'Live photo',
          hint: 'required',
          bytes: _photo,
          height: 260,
          onCamera: () async => _setPhoto(await _pick(ImageSource.camera, CameraDevice.front)),
          onGallery: () async => _setPhoto(await _pick(ImageSource.gallery, CameraDevice.front)),
        ),
        const SizedBox(height: 24),
        // Errors show next to the button, where the receptionist is looking.
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _error == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Shake(key: _shakeKey, child: ErrorBox(_error!)),
                ),
        ),
        FilledButton.icon(
          onPressed: _busy ? null : _submit,
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.verified_user_outlined),
          label: Text(_busy ? 'Checking in…' : 'Verify and check in'),
        ),
      ]),
    );
  }

  void _setPhoto(Uint8List? bytes) {
    if (bytes != null && mounted) setState(() => _photo = bytes);
  }

  void _setIdPhoto(Uint8List? bytes) {
    if (bytes != null && mounted) setState(() => _idPhoto = bytes);
  }
}

/// A step chip that turns green with a tick when done.
class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.label, required this.done});

  final IconData icon;
  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final color = done ? AppColors.success : AppColors.muted;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: done ? AppColors.successSoft : AppColors.greySoft,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(done ? Icons.check_circle_rounded : icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12.5)),
      ]),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Icon(icon, size: 18),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      ]),
    );
  }
}

/// A photo frame with "Take photo" and "Gallery" buttons.
class _PhotoBox extends StatelessWidget {
  const _PhotoBox({
    required this.label,
    required this.hint,
    required this.bytes,
    required this.height,
    required this.onCamera,
    required this.onGallery,
    this.onRemove,
  });

  final String label;
  final String hint;
  final Uint8List? bytes;
  final double height;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final image = bytes;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PressScale(
        onTap: onCamera,
        child: Container(
          height: height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(16)),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: image != null
                ? Image.memory(image, key: ValueKey(image.length), fit: BoxFit.cover, width: double.infinity)
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.photo_camera_outlined, color: Colors.white70, size: 34),
                    const SizedBox(height: 6),
                    Text('$label · $hint', style: const TextStyle(color: Colors.white70)),
                  ]),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onCamera,
            icon: Icon(image == null ? Icons.photo_camera_outlined : Icons.refresh_rounded, size: 18),
            label: Text(image == null ? 'Take photo' : 'Retake'),
          ),
        ),
        const SizedBox(width: 8),
        TextButton.icon(
          onPressed: onGallery,
          icon: const Icon(Icons.photo_library_outlined, size: 18),
          label: const Text('Gallery'),
        ),
        if (image != null && onRemove != null)
          IconButton(tooltip: 'Remove', onPressed: onRemove, icon: const Icon(Icons.close_rounded)),
      ]),
    ]);
  }
}
