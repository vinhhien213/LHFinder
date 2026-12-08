# Handoff: connections (bring your own account)

Done: Connections module (profiles, Keychain, curl upload, SMB URL), Kết nối screen, deep link `connections`, project.yml dependency, docs/connections-contract.md. 325 tests, make build OK.
Not verified: no real SFTP/FTP/SMB server was used; curl config parsing was checked against a closed port only. Keychain code is not unit tested (memory store used).
Blocked for the owner: Drive/OneDrive OAuth client ids, Quick Share Worker API confirmation.
