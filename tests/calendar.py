# SPDX-License-Identifier: GPL-3.0-only
# Adapted from Nayori for Hoshira. See LICENSES/Nayori.md.
"""CalDAV discovery and failure checks; no real network or credential store."""
import importlib.util
from pathlib import Path
import unittest
from subprocess import CompletedProcess
from urllib.error import HTTPError
from unittest.mock import patch
import xml.etree.ElementTree as ET

spec = importlib.util.spec_from_file_location('caldav_worker', Path(__file__).resolve().parents[1] / 'ui/services/caldav_worker.py')
worker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(worker)


class CalendarTests(unittest.TestCase):
    def test_description_links(self):
        for url in ['https://telemost.360.yandex.ru/j/4757447538', 'https://peregovorka.mos.ru/room/rhmtipa4srrk']:
            self.assertEqual(worker.event_link('Встреча: ' + url), url)
            self.assertEqual(worker.event_link('<a href="' + url + '">Войти</a>'), url)
            self.assertEqual(worker.event_link('Документы https://example.org/doc и (' + url + ').'), url)
        self.assertEqual(worker.event_link('Нет ссылки'), '')
        self.assertEqual(worker.event_link('javascript:alert(1) file:///tmp/a'), '')
        self.assertEqual(worker.event_link('https://example.org/?a=1&amp;b=2'), 'https://example.org/?a=1&b=2')

    def test_empty_account(self):
        self.assertEqual(worker.handle({}), {'events': [], 'error': ''})

    def test_reject_insecure_and_embedded_credentials(self):
        for url in ['http://example.org/dav', 'https://user:pass@example.org/dav']:
            with self.assertRaises(ValueError):
                worker.request(url, 'u', 'p', 'PROPFIND', '')

    def test_invalid_input_rejected_before_credentials_or_network(self):
        for url, user in [
            ('https://alice:private@example.org/', 'demo'),
            ('https://example.org/?token=private', 'demo'),
            ('https://example.org:65536/', 'demo'),
            ('https://example.org/', 'demo:private'),
            ('https://example.org/', 'demo\nprivate'),
        ]:
            with patch.object(worker, 'secret') as store, patch.object(worker, 'events') as events:
                with self.assertRaises(worker.CalendarError):
                    worker.handle({'url': url, 'user': user})
                store.assert_not_called()
                events.assert_not_called()

    def test_kde_activation_only_if_standard_provider_unavailable(self):
        for provider in ['org.freedesktop.secrets', 'org.freedesktop.secrets - - - (activatable)', '']:
            with patch.object(worker.subprocess, 'run') as command:
                command.return_value.stdout = provider + '\norg.kde.secretservicecompat - - - (activatable)\n'
                worker.activate_secret_service()
                self.assertEqual(command.call_count, 1 if provider else 2)
                if not provider:
                    self.assertEqual(command.call_args.args[0][-4:], [
                        'StartServiceByName', 'su', 'org.kde.secretservicecompat', '0',
                    ])

    @patch.object(worker, 'activate_secret_service')
    @patch.object(worker.subprocess, 'run')
    def test_pre_rename_lookup(self, run, activate):
        run.side_effect = [CompletedProcess([], 1, '', ''), CompletedProcess([], 0, 'fixture', '')]
        self.assertEqual(worker.secret('same-key'), 'fixture')
        self.assertEqual([c.args[0] for c in run.call_args_list], [
            ['secret-tool', 'lookup', 'application', app, 'account', 'same-key']
            for app in ('hoshira-calendar', 'sorae-calendar')])

    def test_no_legacy_retry_for_existing_key_error_or_store(self):
        for password, code, out, err in [(None, 0, 'current', ''), (None, 1, '', 'locked'),
                                         ('new', 0, '', ''), ('new', 1, '', '')]:
            with patch.object(worker, 'activate_secret_service'), patch.object(worker.subprocess, 'run') as run:
                run.return_value = CompletedProcess([], code, out, err)
                if code:
                    with self.assertRaises(worker.CalendarError):
                        worker.secret('key', password)
                else:
                    self.assertEqual(worker.secret('key', password), password or out)
                run.assert_called_once()
                self.assertIn('hoshira-calendar', run.call_args.args[0])

    def test_http_error_message(self):
        error = HTTPError("https://example.org", 503, "private", {}, None)
        with error, patch.object(worker, "handle", side_effect=error):
            self.assertEqual(worker.process("{}")["error"], worker.TEXT["calendar.http_error"].format(status=503))

    def test_parser_error_is_private(self):
        with patch.object(worker, 'handle', side_effect=ValueError('private')):
            self.assertNotIn('private', worker.process('{}')['error'])

    def test_discovery(self):
        response = ET.fromstring('<d:multistatus xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav"><d:response><d:href>/cal/work/</d:href><d:propstat><d:prop><d:resourcetype><c:calendar/></d:resourcetype></d:prop></d:propstat></d:response></d:multistatus>')
        with patch.object(worker, 'request', return_value=response):
            self.assertEqual(worker.calendars('https://example.org/cal/', 'u', 'p'), ['https://example.org/cal/work/'])

    def test_cross_origin(self):
        with self.assertRaises(ValueError):
            worker.same_origin('https://example.org/', 'https://other.org/calendar')

    def test_password_saved_only_after_success(self):
        with patch.object(worker, 'events', side_effect=ValueError('bad response')), patch.object(worker, 'secret') as store:
            with self.assertRaises(ValueError):
                worker.handle({'url': 'https://example.org/', 'user': 'u', 'password': 'private'})
            store.assert_not_called()


if __name__ == '__main__':
    unittest.main()
