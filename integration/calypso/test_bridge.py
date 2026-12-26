import contextlib
import io
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import calypso_bridge as bridge

class BridgeTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name) / 'Calypso com espacos'
        self.root.mkdir()

    def put(self, name, data=b''):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)

    def source(self):
        for name in bridge.SOURCE_FILES:
            self.put(name)

    def disc(self, sfo=b'BCUS98106'):
        self.put(bridge.DISC + '/PARAM.SFO', sfo)
        (self.root / bridge.DISC / 'USRDIR').mkdir(parents=True, exist_ok=True)

    def call(self, action):
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            return bridge.main([action, '--calypso', str(self.root)])

    def test_missing_source_rejected(self):
        self.assertEqual(self.call('status'), 2)
        self.assertEqual(self.call('setup'), 2)

    def test_wrong_disc_rejected(self):
        self.source(); self.disc(b'BCES00000')
        self.assertEqual(bridge.inspect(self.root)['disc'], 'outro_ou_nao_identificado')
        self.assertEqual(self.call('setup'), 2)

    def test_game_files_required_to_play(self):
        self.source(); self.disc()
        self.assertEqual(self.call('play'), 2)

    def test_status_accepts_spaces_and_complete_source(self):
        self.source(); self.disc()
        self.assertEqual(self.call('status'), 0)
        self.assertEqual(bridge.inspect(self.root)['disc'], 'BCUS98106')

    def test_setup_forwards_paths_and_exit_status(self):
        self.source(); self.disc()
        with patch.object(bridge, 'is_windows', return_value=True), patch.object(bridge.subprocess, 'run') as run:
            run.return_value.returncode = 17
            self.assertEqual(self.call('setup'), 17)
            cmd = run.call_args.args[0]
            self.assertIn(str(self.root), cmd)
            self.assertEqual(cmd[cmd.index('-Action') + 1], 'setup')
            self.assertNotIn('-EvilHD', cmd)

    def test_play_forwards_and_requires_both_files(self):
        self.source(); self.disc(); self.put(bridge.EXE); self.put(bridge.ELF)
        with patch.object(bridge, 'is_windows', return_value=True), patch.object(bridge.subprocess, 'run') as run:
            run.return_value.returncode = 0
            self.assertEqual(self.call('play'), 0)
            self.assertEqual(run.call_args.args[0][-1], 'play')

if __name__ == '__main__':
    unittest.main()
