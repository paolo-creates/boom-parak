# Android thermal receipts

Open **Settings → Printer Settings** from the navigation rail or the compact menu.
Choose Bluetooth or USB OTG, grant the requested permissions, select a device,
and use **Test Print**. Bluetooth printers must support the Serial Port Profile
(SPP) and be paired. Pairing is managed by Android; **Forget saved printer**
removes the app's selection. USB supports printer class bulk OUT endpoints and
serial devices supported by usb-serial-for-android. For serial devices, set the
baud rate to match the printer (8 data bits, no parity, one stop bit).

Auto-print and auto-reconnect default to on. A confirmed sale is retained even
when printing fails. Use **Retry Print** in the banner or **Reprint receipt**
in Sales. A failed write may have printed part of the receipt; check the paper
before retrying. The app does not automatically resend failed receipt bytes.
USB permission may need to be granted again after unplugging. Bluetooth and
USB writes indicate delivery to the transport, not proof that paper came out.

## Check the self-test sheet

1. With the printer powered off, hold its feed button while powering it on
   (consult the model manual if this differs).
2. Look for **ESC/POS** or an Epson compatible command mode. TSPL and CPCL are
   listed for identification and require another renderer; receipt printing
   is disabled when either is selected.
3. Check the listed paper width and font columns: select 58 mm / 32 or
   80 mm / 48. Actual columns vary by font and printable width.
4. Match USB serial baud rate if listed. Run **Test Print** and check the ruler,
   line items, and alignment. Enable cutting only if the printer has a cutter.

Receipts use ASCII with PHP amounts; unsupported characters are replaced with
question marks. Printers requiring a different code page or proprietary
protocol need a corresponding renderer.

Printer settings and confirmed receipt snapshots are stored in SQLite.
The existing checkout still commits through Supabase; this feature does not
add offline sale synchronization. Saved snapshots can be retried without a
network connection. Older receipts without snapshots are loaded from Supabase.
