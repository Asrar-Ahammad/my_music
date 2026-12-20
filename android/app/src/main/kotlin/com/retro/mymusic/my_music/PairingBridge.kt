package com.retro.mymusic.my_music

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.net.NetworkInterface
import java.util.Collections

internal fun bindPairing(messenger: BinaryMessenger) {
    // Serialized background queue keeps modular arithmetic off the UI thread.
    val sessions = mutableMapOf<String, ManualPairing>()
    MethodChannel(messenger, "mymusic/pairing", StandardMethodCodec.INSTANCE,
        messenger.makeBackgroundTaskQueue()).setMethodCallHandler { call, result ->
        val id = call.argument<String>("nonce") ?: ""
        try {
            val round = call.argument<Int>("round") ?: 0
            when (call.method) {
                "broadcasts" -> result.success(Collections.list(NetworkInterface.getNetworkInterfaces())
                    .filter { it.isUp && !it.isLoopback && !it.name.startsWith("rmnet") && !it.name.startsWith("tun") }
                    .flatMap { it.interfaceAddresses }.mapNotNull { it.broadcast?.hostAddress }.distinct())
                "produce" -> {
                    if (round == 1) {
                        check(sessions.size < 6 && !sessions.containsKey(id))
                        sessions[id] = ManualPairing(call.argument<String>("pin")!!, id,
                            call.argument<String>("digits")!!, call.argument<Boolean>("sender")!!)
                    }
                    result.success(sessions.getValue(id).produce(round))
                }
                "accept" -> {
                    sessions.getValue(id).accept(round, call.argument<String>("message")!!)
                    if (round == 3) sessions.remove(id)
                    result.success(null)
                }
                "close" -> { sessions.remove(id); result.success(null) }
                else -> result.notImplemented()
            }
        } catch (_: Exception) {
            sessions.remove(id)
            result.error("pairing", "Could not verify pairing code", null)
        }
    }
}
