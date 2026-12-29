import hashlib
from pathlib import Path
import subprocess
import unittest
from unittest.mock import patch

from script.signing_identity import installed_identity


class SigningIdentityTests(unittest.TestCase):
    def resolve(self, certificates, identities, details='Authority=Apple Development: Example'):
        def run(args, **options):
            if args[0] == '/usr/bin/codesign':
                self.assertIn('--extract-certificates', args)
                self.assertEqual(args[-1], '/Applications/LG TV.app')
                for i, cert in enumerate(certificates):
                    (Path(options['cwd']) / ('codesign' + str(i))).write_bytes(cert)
                return subprocess.CompletedProcess(args, 0, '', details)
            self.assertEqual(args, ['/usr/bin/security', 'find-identity', '-v', '-p', 'codesigning'])
            listing = ''.join('  %d) %s "Apple Development: Example"\n' %
                              (i, hashlib.sha1(cert).hexdigest().upper())
                              for i, cert in enumerate(identities, 1))
            return subprocess.CompletedProcess(args, 0, listing, '')

        with patch('script.signing_identity.subprocess.run', side_effect=run):
            return installed_identity(Path('/Applications/LG TV.app'))

    def test_duplicate_names_use_installed_leaf_even_when_listed_second(self):
        chosen = self.resolve([b'original', b'issuer'], [b'new', b'original'])
        self.assertEqual(chosen, hashlib.sha1(b'original').hexdigest().upper())

    def test_unavailable_leaf_does_not_select_another_matching_name(self):
        with self.assertRaisesRegex(SystemExit, '有效签名身份'):
            self.resolve([b'original', b'issuer'], [b'new', b'issuer'])

    def test_missing_leaf_does_not_fall_back_to_ad_hoc(self):
        with self.assertRaisesRegex(SystemExit, '无法提取'):
            self.resolve([], [b'new'])

    def test_ad_hoc_installation_is_preserved(self):
        self.assertEqual(self.resolve([], [], 'Signature=adhoc\n'), '-')
