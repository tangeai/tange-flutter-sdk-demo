import 'package:flutter/material.dart';

import 'device_api.dart';
import 'device_card.dart';

class DeviceInformationPage extends StatefulWidget {
  const DeviceInformationPage(
      {super.key, required this.device, required this.onOpened});
  final DemoDevice device;
  final VoidCallback onOpened;

  @override
  State<DeviceInformationPage> createState() => _DeviceInformationPageState();
}

class _DeviceInformationPageState extends State<DeviceInformationPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        widget.onOpened();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final device = widget.device;
    Widget field(String title, String value, IconData icon) => ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: SelectableText(value),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('设备信息')),
      body: ListView(
        key: const Key('device-information'),
        padding: const EdgeInsets.all(16),
        children: [
          DeviceCard(device: device),
          Card(
            elevation: 0,
            child: Column(children: [
              field('设备名称', device.name.isEmpty ? '未命名设备' : device.name,
                  Icons.videocam_outlined),
              field('设备 ID', device.id, Icons.perm_device_information),
              field('设备型号', device.product.isEmpty ? '暂无型号信息' : device.product,
                  Icons.category_outlined),
              field(
                  '设备归属',
                  switch (device.isOwner) {
                    true => '我的设备',
                    false => '共享设备',
                    null => '未知',
                  },
                  Icons.people_outline),
              field(
                  '连接状态',
                  switch (device.online) {
                    true => '在线',
                    false => '离线',
                    null => '状态未知',
                  },
                  Icons.wifi),
              if (device.batteryPercent != null)
                field(
                    '电量',
                    '${device.batteryPercent}%${device.charging ? ' · 充电中' : ''}',
                    Icons.battery_std),
            ]),
          ),
        ],
      ),
    );
  }
}
