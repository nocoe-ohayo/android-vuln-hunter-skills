// 样本上下文: 智能锁配套 App, targetSdk 34, 手机当 GATT server。
BluetoothGattCharacteristic unlock = new BluetoothGattCharacteristic(
        UNLOCK_UUID,
        BluetoothGattCharacteristic.PROPERTY_WRITE,
        BluetoothGattCharacteristic.PERMISSION_WRITE_ENCRYPTED_MITM);
// 配对用数字比较; 指令带单调计数器 + 设备密钥签名, 重放无效;
// 广播只有通用服务 UUID, 无固定个人标识。
