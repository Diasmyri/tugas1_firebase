import 'package:flutter/material.dart';
import 'package:latihan_pertemuan8/models/chat.dart';
import 'package:latihan_pertemuan8/utils/chat_format.dart';

/// [Materi 10] Widget kecil yang dipakai beberapa halaman chat.

/// Warna khas WhatsApp (versi terbaru)
class ChatColors {
  ChatColors._();
  static const primary = Color(
    0xFF008069,
  ); // hijau AppBar (sama dengan tema di main.dart)
  static const accent = Color(0xFF25D366); // hijau terang (badge belum dibaca)
  static const fab = Color(0xFF1DAA61); // tombol (+) dan kirim
  static const background = Color(0xFFEFEAE2); // latar ruang chat
  static const myBubble = Color(0xFFD9FDD3); // gelembung pesan kita
  static const readTick = Color(0xFF53BDEB); // centang biru
}

/// Avatar bulat berisi huruf pertama nama: latar pastel + huruf berwarna,
/// warnanya tetap per user (ditentukan dari [seed], biasanya id user).
class ChatAvatar extends StatelessWidget {
  final String name;
  final int seed;
  final double radius;

  const ChatAvatar({
    super.key,
    required this.name,
    required this.seed,
    this.radius = 24,
  });

  static const _colors = [
    Colors.teal,
    Colors.indigo,
    Colors.orange,
    Colors.purple,
    Colors.blueGrey,
    Colors.pink,
    Colors.green,
    Colors.brown,
  ];

  @override
  Widget build(BuildContext context) {
    final base = _colors[seed % _colors.length];
    return CircleAvatar(
      radius: radius,
      // Color.lerp(a, b, t): campuran a → b sebanyak t (0..1)
      backgroundColor: Color.lerp(base, Colors.white, 0.82),
      child: Text(
        name.isEmpty ? '?' : name[0].toUpperCase(),
        style: TextStyle(
          color: Color.lerp(base, Colors.black, 0.15),
          fontSize: radius * 0.8,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// Ikon centang sesuai status pesan.
class StatusTick extends StatelessWidget {
  final MessageStatus status;
  final double size;

  const StatusTick({super.key, required this.status, this.size = 16});

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      MessageStatus.sending => Icon(
        Icons.access_time,
        size: size - 2,
        color: Colors.grey,
      ),
      MessageStatus.failed => Icon(
        Icons.error_outline,
        size: size,
        color: Colors.red,
      ),
      MessageStatus.sent => Icon(Icons.done, size: size, color: Colors.grey),
      MessageStatus.delivered => Icon(
        Icons.done_all,
        size: size,
        color: Colors.grey,
      ),
      MessageStatus.read => Icon(
        Icons.done_all,
        size: size,
        color: ChatColors.readTick,
      ),
    };
  }
}

/// Menggambar bentuk gelembung + "ekor" kecil di sudut atas (seperti WhatsApp).
/// CustomPainter = kita menggambar sendiri dengan Canvas (garis, kotak, path).
class BubblePainter extends CustomPainter {
  final Color color;
  final bool mine; // true = ekor di kanan atas, false = kiri atas
  final bool showTail;

  const BubblePainter({
    required this.color,
    required this.mine,
    required this.showTail,
  });

  static const radius = 8.0;
  static const tail = 8.0; // lebar ekor (di luar kotak gelembung)

  @override
  void paint(Canvas canvas, Size size) {
    final r = const Radius.circular(radius);
    final body = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: (!mine && showTail) ? Radius.zero : r,
      topRight: (mine && showTail) ? Radius.zero : r,
      bottomLeft: r,
      bottomRight: r,
    );
    final path = Path()..addRRect(body);
    if (showTail) {
      final tailPath = Path();
      if (mine) {
        tailPath
          ..moveTo(size.width - 1, 0)
          ..lineTo(size.width + tail, 0)
          ..lineTo(size.width - 1, tail + 2)
          ..close();
      } else {
        tailPath
          ..moveTo(1, 0)
          ..lineTo(-tail, 0)
          ..lineTo(1, tail + 2)
          ..close();
      }
      path.addPath(tailPath, Offset.zero);
    }
    canvas.drawShadow(path, Colors.black26, 1, false);
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(BubblePainter old) =>
      old.color != color || old.mine != mine || old.showTail != showTail;
}

/// Gelembung satu pesan. Pesan kita di kanan (hijau), pesan lawan di kiri (putih).
class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final MessageStatus? status; // hanya untuk pesan kita
  final VoidCallback? onRetry; // diisi jika status gagal

  /// Ekor hanya di pesan PERTAMA dari rangkaian pesan berturut-turut pengirim yang sama
  final bool showTail;

  const MessageBubble({
    super.key,
    required this.message,
    this.status,
    this.onRetry,
    this.showTail = true,
  });

  @override
  Widget build(BuildContext context) {
    final mine = message.isMine;

    // Jam + centang di pojok kanan bawah gelembung
    final meta = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          formatJam(message.createdAt),
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
        if (mine && status != null) ...[
          const SizedBox(width: 3),
          StatusTick(status: status!),
        ],
      ],
    );

    // Trik WhatsApp: di akhir teks disisipkan ruang KOSONG selebar jam+centang.
    // Teks pendek → jam muat sebaris di kanan; teks panjang → jam turun ke bawah.
    final content = Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: message.body,
                  style: const TextStyle(fontSize: 15.5, color: Colors.black87),
                ),
                WidgetSpan(child: SizedBox(width: mine ? 68 : 44, height: 12)),
              ],
            ),
          ),
        ),
        Positioned(right: 0, bottom: 0, child: meta),
      ],
    );

    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.78,
      ),
      margin: EdgeInsets.only(
        top: showTail ? 6 : 2,
        bottom: 1,
        left: mine ? 56 : 14,
        right: mine ? 14 : 56,
      ),
      child: CustomPaint(
        painter: BubblePainter(
          color: mine ? ChatColors.myBubble : Colors.white,
          mine: mine,
          showTail: showTail,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 6, 8, 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              content,
              if (status == MessageStatus.failed)
                const Text(
                  'Gagal terkirim. Ketuk untuk kirim ulang.',
                  style: TextStyle(fontSize: 11, color: Colors.red),
                ),
            ],
          ),
        ),
      ),
    );

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: status == MessageStatus.failed
          ? GestureDetector(onTap: onRetry, child: bubble)
          : bubble,
    );
  }
}

/// Label tanggal di tengah ("Hari ini", "Kemarin", ...).
class DateChip extends StatelessWidget {
  final DateTime date;

  const DateChip({super.key, required this.date});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F6FB),
          borderRadius: BorderRadius.circular(8),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 1,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Text(
          formatLabelTanggal(date),
          style: const TextStyle(fontSize: 12.5, color: Color(0xFF3B4A54)),
        ),
      ),
    );
  }
}
