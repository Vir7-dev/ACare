import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// Satu pesan di ruang chat.
class PesanChat {
  final String teks;
  final bool dariSaya;
  final String jam;

  const PesanChat(this.teks, {required this.dariSaya, required this.jam});
}

/// Ruang chat pelanggan <-> teknisi selama pesanan berjalan. Dipakai di
/// sisi pelanggan (ChatTeknisiPage) dan sisi teknisi (ChatPelangganPage).
// TODO(backend): ganti pesan contoh dengan chat realtime dari API.
class RuangChat extends StatefulWidget {
  /// Nama lawan bicara.
  final String judul;

  /// Keterangan di bawah nama, misal "Teknisi ACare • Online".
  final String subjudul;

  final List<PesanChat> pesanAwal;

  /// Balasan otomatis (contoh) setelah pesan terkirim.
  final String balasan;

  /// Saran pesan cepat di atas kolom tulis.
  final List<String> pesanCepat;

  const RuangChat({
    super.key,
    required this.judul,
    required this.subjudul,
    required this.pesanAwal,
    required this.balasan,
    this.pesanCepat = const [],
  });

  @override
  State<RuangChat> createState() => _RuangChatState();
}

class _RuangChatState extends State<RuangChat> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  late final List<PesanChat> _pesan = List.of(widget.pesanAwal);

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Jam sekarang dengan format 24 jam, mis. "12.24".
  String get _jamSekarang {
    final sekarang = DateTime.now();
    final jam = sekarang.hour.toString().padLeft(2, '0');
    final menit = sekarang.minute.toString().padLeft(2, '0');
    return '$jam.$menit';
  }

  void _kirim([String? teks]) {
    final isi = (teks ?? _input.text).trim();
    if (isi.isEmpty) return;
    final jam = _jamSekarang;
    setState(() {
      _pesan.add(PesanChat(isi, dariSaya: true, jam: jam));
      _pesan.add(PesanChat(widget.balasan, dariSaya: false, jam: jam));
    });
    _input.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) => _gulirKeBawah());
  }

  void _gulirKeBawah() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.latar,
      appBar: AppBar(
        backgroundColor: AppColors.biru,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            const CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.garis,
              child: Icon(Icons.person, size: 20, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.judul,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    widget.subjudul,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.garisLembut),
                    ),
                    child: Text(
                      'Hari ini',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: AppColors.teksSamar,
                      ),
                    ),
                  ),
                ),
                for (final pesan in _pesan) _Gelembung(pesan: pesan),
              ],
            ),
          ),
          if (widget.pesanCepat.isNotEmpty)
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                itemCount: widget.pesanCepat.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ActionChip(
                  label: Text(
                    widget.pesanCepat[i],
                    style: GoogleFonts.plusJakartaSans(fontSize: 12),
                  ),
                  backgroundColor: Colors.white,
                  onPressed: () => _kirim(widget.pesanCepat[i]),
                ),
              ),
            ),
          _KolomInput(controller: _input, onKirim: _kirim),
        ],
      ),
    );
  }
}

/// Kolom tulis pesan + tombol kirim.
class _KolomInput extends StatelessWidget {
  final TextEditingController controller;
  final void Function([String? teks]) onKirim;

  const _KolomInput({required this.controller, required this.onKirim});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.garisLembut)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (teks) => onKirim(teks),
                  style: GoogleFonts.plusJakartaSans(fontSize: 12.5),
                  decoration: InputDecoration(
                    hintText: 'Tulis pesan yang sopan dan jelas...',
                    hintStyle: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      color: AppColors.teksSamar,
                    ),
                    filled: true,
                    fillColor: AppColors.latar,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: _garisInput(),
                    enabledBorder: _garisInput(),
                    focusedBorder: _garisInput(color: AppColors.biru),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 44,
                height: 44,
                child: ElevatedButton(
                  onPressed: onKirim,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.biru,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                  ),
                  child: const Icon(Icons.send, size: 19),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

OutlineInputBorder _garisInput({Color color = AppColors.garis}) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide(color: color),
    );

class _Gelembung extends StatelessWidget {
  final PesanChat pesan;

  const _Gelembung({required this.pesan});

  @override
  Widget build(BuildContext context) {
    final dariSaya = pesan.dariSaya;

    return Align(
      alignment: dariSaya ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 7),
        decoration: BoxDecoration(
          color: dariSaya ? AppColors.biru : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: Radius.circular(dariSaya ? 12 : 2),
            bottomRight: Radius.circular(dariSaya ? 2 : 12),
          ),
          border: dariSaya ? null : Border.all(color: AppColors.garisLembut),
        ),
        child: Column(
          crossAxisAlignment: dariSaya
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Text(
              pesan.teks,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                height: 1.4,
                color: dariSaya ? Colors.white : Colors.black87,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              pesan.jam,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                color: dariSaya ? Colors.white70 : AppColors.teksSamar,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
