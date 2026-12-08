# Connections

Bring-your-own-account connections: the customer enters their own server and login; the app only provides the connection.
Profiles (no secrets) live in a JSON file; passwords live in the Keychain. Upload goes through the system `curl`
(FTP, FTPS, SFTP); SMB is mounted by macOS itself. Imports Foundation and Security only.
