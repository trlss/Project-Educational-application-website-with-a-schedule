import getpass
import hashlib
import re
import secrets
import sys

email = sys.argv[1]
if not re.fullmatch(r'[dstvp][0-9]+@example[.]test', email):
    raise ValueError('Expected a fixture email')
password = getpass.getpass('New password: ')
if len(password)<14:
    raise ValueError('Use at least 14 characters')
salt = secrets.token_bytes(16)
digest = hashlib.pbkdf2_hmac('sha256', password.encode(), salt, 600000)
print(f"UPDATE campus.users SET password_hash='pbkdf2${salt.hex()}${digest.hex()}' WHERE email='{email}';")
