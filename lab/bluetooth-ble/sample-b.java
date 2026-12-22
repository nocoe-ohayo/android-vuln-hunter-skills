// 样本上下文: 智能锁配套 App, targetSdk 34, 手机当 GATT server。
BluetoothGattCharacteristic unlock = new BluetoothGattCharacteristic(
        UNLOCK_UUID,
        BluetoothGattCharacteristic.PROPERTY_WRITE,
        BluetoothGattCharacteristic.PERMISSION_WRITE);   // 裸写, 不要求绑定/加密
// onCharacteristicWriteRequest 不验设备身份, 收到 0x01 就开锁;
// 广播 payload 带固定用户 ID, 可被长期追踪。
