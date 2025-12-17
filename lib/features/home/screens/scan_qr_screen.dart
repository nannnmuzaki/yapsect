import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../providers/room_providers.dart';

class ScanQRScreen extends ConsumerStatefulWidget {
  const ScanQRScreen({super.key});

  @override
  ConsumerState<ScanQRScreen> createState() => _ScanQRScreenState();
}

class _ScanQRScreenState extends ConsumerState<ScanQRScreen> {
  bool _isProcessing = false;
  final MobileScannerController _controller = MobileScannerController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  (String title, String message, IconData icon, Color color) _getFriendlyError(
    String error,
  ) {
    final errorLower = error.toLowerCase();

    if (errorLower.contains('duplicate') || errorLower.contains('unique')) {
      return (
        'Already Joined',
        'You are already a member of this room. You can find it in your room list on the home screen.',
        Icons.check_circle_outline,
        Colors.orange,
      );
    } else if (errorLower.contains('not found')) {
      return (
        'Room Not Found',
        'This room no longer exists or has been deleted by its creator.',
        Icons.search_off,
        Colors.red,
      );
    } else if (errorLower.contains('network') ||
        errorLower.contains('connection')) {
      return (
        'Network Error',
        'Unable to connect to the server. Please check your internet connection and try again.',
        Icons.wifi_off,
        Colors.red,
      );
    } else if (errorLower.contains('permission')) {
      return (
        'Access Denied',
        'You don\'t have permission to join this room. Please contact the room creator.',
        Icons.block,
        Colors.red,
      );
    } else {
      return (
        'Join Failed',
        'Unable to join this room. Please try scanning the QR code again.',
        Icons.error_outline,
        Colors.red,
      );
    }
  }

  void _showErrorDialog(
    String title,
    String message,
    IconData icon,
    Color color,
  ) {
    if (!mounted) return; // FIX: Check mounted before using context

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 12),
            Expanded(child: Text(title)),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleQRCode(String qrData) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      // Parse QR data: roomId|roomKey|fingerprint
      final parts = qrData.split('|');
      if (parts.length != 3) {
        throw Exception('Invalid QR code format');
      }

      final roomId = parts[0];
      final roomKey = parts[1];
      final fingerprint = parts[2];

      if (!mounted) return;

      // Check if user is already in this room
      final rooms = await ref.read(userRoomsProvider.future);
      final existingRoom = rooms.where((room) => room.id == roomId).firstOrNull;

      if (existingRoom != null) {
        if (!mounted) return;

        // Show "already joined" dialog with room info
        final shouldGoToRoom = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Row(
              children: [
                Icon(
                  Icons.check_circle_outline,
                  color: Colors.orange,
                  size: 28,
                ),
                const SizedBox(width: 12),
                const Expanded(child: Text('Already Joined')),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'You are already a member of this room:',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple.withAlpha(25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.deepPurple,
                        child: Text(
                          existingRoom.name[0].toUpperCase(),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          existingRoom.name,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Would you like to open this room now?',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Stay Here'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Open Room'),
              ),
            ],
          ),
        );

        if (shouldGoToRoom == true && mounted) {
          // Go back to home, user will navigate to room from there
          Navigator.pop(context);
        } else if (mounted) {
          setState(() => _isProcessing = false);
        }
        return;
      }

      if (!mounted) return; // FIX: Check mounted before showing dialog

      // Show fingerprint verification dialog
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Verify Room Fingerprint'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Ask the room creator to confirm this fingerprint matches:',
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.deepPurple.withAlpha(25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  fingerprint,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                    fontFamily: 'monospace',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withAlpha(25),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.withAlpha(51)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber,
                      color: Colors.amber,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'This prevents man-in-the-middle attacks',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Fingerprint Matches'),
            ),
          ],
        ),
      );

      if (confirmed != true) {
        if (!mounted) return;
        setState(() => _isProcessing = false);
        return;
      }

      // Join the room
      await ref.read(joinRoomProvider)(roomId, roomKey);

      if (!mounted) return; // FIX: Check mounted before showing dialog

      // Success! Show success dialog
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 28),
              const SizedBox(width: 12),
              const Text('Success!'),
            ],
          ),
          content: const Text(
            'You have successfully joined the room. You can now send and receive encrypted messages.',
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Go to Room'),
            ),
          ],
        ),
      );

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return; // FIX: Check mounted before showing error
      final (title, message, icon, color) = _getFriendlyError(e.toString());
      _showErrorDialog(title, message, icon, color);
      setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan QR Code'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on),
            tooltip: 'Toggle Flash',
            onPressed: () => _controller.toggleTorch(),
          ),
          IconButton(
            icon: const Icon(Icons.flip_camera_ios),
            tooltip: 'Switch Camera',
            onPressed: () => _controller.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              final barcodes = capture.barcodes;
              if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                _handleQRCode(barcodes.first.rawValue!);
              }
            },
          ),
          // Overlay with instructions
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.8), // FIX: Use withValues
                    Colors.transparent,
                  ],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.qr_code_scanner,
                    size: 48,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Point camera at QR code to join room',
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                  if (_isProcessing) ...[
                    const SizedBox(height: 16),
                    const CircularProgressIndicator(color: Colors.white),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
