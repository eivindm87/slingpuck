import 'package:material_ui/material_ui.dart';

class NetworkStatus {
  NetworkStatus({
    required this.isConnected,
    required this.isReconnecting,
    this.lastError,
  });

  final bool isConnected;
  final bool isReconnecting;
  final String? lastError;

  bool get isHealthy => isConnected && !isReconnecting;
}

class NetworkIndicator extends StatelessWidget {
  const NetworkIndicator({
    required this.status,
    super.key,
  });

  final NetworkStatus status;

  @override
  Widget build(BuildContext context) {
    if (status.isHealthy) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.cloud_done, color: Color(0xff4bd1a0), size: 12),
          SizedBox(width: 4),
          Text(
            'CONNECTED',
            style: TextStyle(
              color: Color(0xff4bd1a0),
              fontSize: 8,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      );
    }

    if (status.isReconnecting) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(
              strokeWidth: 1.5,
              valueColor: AlwaysStoppedAnimation<Color>(
                Color(0xfff6c85f),
              ),
            ),
          ),
          SizedBox(width: 4),
          Text(
            'RECONNECTING',
            style: TextStyle(
              color: Color(0xfff6c85f),
              fontSize: 8,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: const [
        Icon(Icons.cloud_off, color: Color(0xffff8c86), size: 12),
        SizedBox(width: 4),
        Text(
          'DISCONNECTED',
          style: TextStyle(
            color: Color(0xffff8c86),
            fontSize: 8,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}
