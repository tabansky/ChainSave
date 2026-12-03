enum PairingRole { source, target }

enum PairingPhase {
  idle,
  creatingCode,
  waitingForPeer,
  waitingForSas,
  sasConfirmed,
  preparingSnapshot,
  uploading,
  waitingForApply,
  downloading,
  applying,
  complete,
  failed,
}

class PairingState {
  const PairingState({
    required this.role,
    required this.phase,
    this.code,
    this.sas,
    this.sent = 0,
    this.total = 0,
    this.error,
  });

  final PairingRole role;
  final PairingPhase phase;
  final String? code;
  final String? sas;
  final int sent;
  final int total;
  final String? error;
}
