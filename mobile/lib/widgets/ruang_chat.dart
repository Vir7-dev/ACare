import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/api_client.dart';
import '../services/chat_service.dart';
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
/// Pesan diambil dari server dan diperiksa berkala; setelah pesanan
/// berakhir riwayat tetap bisa dibaca tapi tidak bisa membalas.
class RuangChat extends StatefulWidget {
  final int idPesanan;

  /// Nama lawan bicara.
  final String judul;

  /// Keterangan di bawah nama, misal "Teknisi ACare".
  final String subjudul;

  /// Saran pesan cepat di atas kolom tulis.
  final List<String> pesanCepat;

  /// Selang pemeriksaan pesan baru.
  static Duration selangPeriksa = const Duration(seconds: 3);

  const RuangChat({
    super.key,
    required this.idPesanan,
    required this.judul,
    required this.subjudul,
    this.pesanCepat = const [],
  });

  @override
  State<RuangChat> createState() => _RuangChatState();
}

class _RuangChatState extends State<RuangChat> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  final List<PesanServer> _pesan = [];
  bool _memuat = true;
  bool _mengirim = false;
  bool _bisaKirim = true;
  String? _galat;
  Timer? _timer;
  bool _sedangPeriksa = false;

  @override
  void initState() {
    super.initState();
    _periksa();
    _timer = Timer.periodic(RuangChat.selangPeriksa, (_) => _periksa());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Ambil pesan yang belum ada (setelah id terakhir).
  Future<void> _periksa() async {
    if (_sedangPeriksa) return;
    _sedangPeriksa = true;
    try {
      final (baru, bisaKirim) = await ChatService.muat(
        widget.idPesanan,
        setelah: _pesan.isEmpty ? null : _pesan.last.id,
      );
      if (!mounted) return;
      final ada = {for (final p in _pesan) p.id};
      final tambah = baru.where((p) => !ada.contains(p.id)).toList();
      setState(() {
        _pesan.addAll(tambah);
        _bisaKirim = bisaKirim;
        _memuat = false;
        _galat = null;
      });
      if (tambah.isNotEmpty) _gulirNanti();
    } on ApiException catch (e) {
      if (mounted && _memuat) {
        setState(() {
          _memuat = false;
          _galat = e.pesan;
        });
      }
    } finally {
      _sedangPeriksa = false;
    }
  }

  Future<void> _kirim([String? teks]) async {
    final isi = (teks ?? _input.text).trim();
    if (isi.isEmpty || _mengirim || !_bisaKirim) return;
    setState(() => _mengirim = true);
    try {
      final p = await ChatService.kirim(widget.idPesanan, isi);
      if (!mounted) return;
      setState(() {
        if (!_pesan.any((x) => x.id == p.id)) _pesan.add(p);
      });
      if (teks == null) _input.clear();
      _gulirNanti();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.kode == 'chat_ditutup') setState(() => _bisaKirim = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.pesan)));
    } finally {
      if (mounted) setState(() => _mengirim = false);
    }
  }

  void _gulirNanti() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _gulirKeBawah());

  void _gulirKeBawah() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  static String _jam(DateTime w) =>
      '${w.hour.toString().padLeft(2, '0')}.'
      '${w.minute.toString().padLeft(2, '0')}';

  Widget _isi() {
    if (_memuat) {
      return const Center(
        child: CircularProgressIndicator(key: Key('memuat-chat')),
      );
    }
    if (_pesan.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _galat ??
                (_bisaKirim
                    ? 'Belum ada pesan. Sapa ${widget.judul} lebih dulu.'
                    : 'Tidak ada pesan di pesanan ini.'),
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: AppColors.teksSamar,
            ),
          ),
        ),
      );
    }
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      children: [
        for (final p in _pesan)
          _Gelembung(
            pesan: PesanChat(p.isi, dariSaya: p.dariSaya, jam: _jam(p.waktu)),
          ),
      ],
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
          Expanded(child: _isi()),
          if (!_bisaKirim)
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: SafeArea(
                top: false,
                child: Text(
                  'Chat ditutup karena pesanan sudah berakhir.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: AppColors.teksSamar,
                  ),
                ),
              ),
            )
          else ...[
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
                    onPressed: _mengirim
                        ? null
                        : () => _kirim(widget.pesanCepat[i]),
                  ),
                ),
              ),
            _KolomInput(
              controller: _input,
              onKirim: _kirim,
              mengirim: _mengirim,
            ),
          ],
        ],
      ),
    );
  }
}

/// Kolom tulis pesan + tombol kirim.
class _KolomInput extends StatelessWidget {
  final TextEditingController controller;
  final Future<void> Function([String? teks]) onKirim;
  final bool mengirim;

  const _KolomInput({
    required this.controller,
    required this.onKirim,
    this.mengirim = false,
  });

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
                  onSubmitted: (_) => onKirim(),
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
                  onPressed: mengirim ? null : () => onKirim(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.biru,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                  ),
                  child: mengirim
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send, size: 19),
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
