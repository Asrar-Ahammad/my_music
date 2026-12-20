# Backup & Transfer on Android

Open **Settings → Backup & Transfer**. Keep the original library until you have checked the receiving phone.

- **Send music** pairs with **Receive** on the same local Wi-Fi network. Scan the QR code or enter the pairing details and compare the confirmation codes on both phones. Pair again if the session expires. Internet access and an account are unnecessary.
- **Create backup** writes a MyMusic archive. Save all numbered parts together. Password protection is optional. Keep the password separately because the app cannot recover it.
- **Update backup** reuses data in earlier parts. Keep the earlier files alongside the update. Use **Make standalone copy** before moving the latest snapshot alone. Verify the copy before removing any originals. Reminders are optional and never start a backup.
- **Restore backup** lets you choose destinations for the original folders. Grant access to the selected storage and review conflicts before importing. Check unresolved songs before replacing a playlist. Restart the app to apply staged playback settings and the paused queue.
- For one playlist, open its export menu. Include the music when the receiving phone lacks the tracks. M3U8 contains unencrypted paths only. Select the corresponding music root when importing.

## Physical device checks before release

Use two Android phones and a disposable test library. Record file counts, independent checksums, playlist order, favorite tracks, history and queue position before starting.

1. Disable mobile data and disconnect the Wi-Fi router from the internet. Test QR and manual pairing. Reject a pairing, then reconnect and transfer.
2. Include two identical copies in different folders, different files with the same name, synced lyrics and a missing song. Check both copy policies and all playlist conflict actions. Compare the result with the original inventory.
3. Lock both screens, interrupt Wi-Fi, terminate the app and reboot during separate transfers. Resume and check for duplicate entries, incomplete files and lost playlist positions.
4. Restore split and encrypted backups. Try a wrong password, a damaged part and a missing part. Disconnect removable storage, try a different drive and reconnect the original.
5. Change one track and create an update. Restore it with its dependencies, then test a standalone copy in isolation.
6. Start audio in another app before reopening MyMusic. Confirm playback stays paused and check queue order, position and supported audio settings. Play samples from each destination.

## Pairing in 2.8.1

Select **Send music** and leave the pairing screen open. On the other phone select **Receive**. Scan the QR code or enter all six digits, including leading zeros, then tap **Connect**. Compare the separate confirmation number on both phones before approving. To use six digits, both phones need version 2.8.1 or newer. QR pairing remains compatible with 2.8.0.

The sender listens for local discovery probes on UDP port 41823. Discovery advertises a temporary address, port and certificate fingerprint. The Android J-PAKE exchange uses the six digits locally, binds both participants to the certificate fingerprint and a receiver nonce, and requires explicit key confirmation before returning the existing QR credential over TLS. Manual pairing closes after ten minutes, five unsuccessful attempts, successful pairing or cancellation.

If discovery fails, check that the phones share the same Wi-Fi network or hotspot and try the QR code. QR bypasses broadcast discovery but still needs a working local connection between phones. Guest networks with client isolation can block both methods.
