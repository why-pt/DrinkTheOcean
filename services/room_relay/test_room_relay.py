"""Loopback-only wire tests; invoke python3 test_room_relay.py [using ROOM_TEST_PORT]."""
import asyncio
import json
import os
import unittest

from websockets.asyncio.client import connect
from websockets.exceptions import ConnectionClosed
from room_relay import RoomRelay, ALPHABET, listener


class RelayChecks(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.relay = RoomRelay(waiting=2., idle=2., lifetime=4., tick=.02)
        self.server = await listener(self.relay, int(os.environ.get("ROOM_TEST_PORT", "0")))
        self.uri = "ws://127.0.0.1:%s/room" % self.server.sockets[0].getsockname()[1]
        self.open = []

    async def asyncTearDown(self):
        for peer in self.open:
            await peer.close()
        self.server.close()
        await self.server.wait_closed()
        self.assertEqual(self.relay.rooms, {})
        self.assertEqual(self.relay.clients, 0)

    async def sock(self):
        s = await connect(self.uri, compression=None, proxy=None)
        self.open.append(s)
        return s

    async def msg(self, sock):
        return json.loads(await asyncio.wait_for(sock.recv(), 1.))

    async def host(self):
        h = await self.sock()
        await h.send('{"op":"create"}')
        res = await self.msg(h)
        self.assertEqual(res["op"], "created")
        code = res["code"]
        self.assertTrue(len(code) == 8 and all(c in ALPHABET for c in code))
        return h, code

    async def pair(self):
        h, code = await self.host()
        g = await self.sock()
        await g.send(json.dumps(dict(op="join",code=code[:4].lower()+"-"+code[4:])))
        self.assertEqual(await self.msg(h), {"op":"ready"})
        self.assertEqual(await self.msg(g), {"op":"ready"})
        return h, g, code

    async def test_forward_exactly_own_pair_in_both_directions(self):
        ha, ga, _ = await self.pair()
        hb, gb, _ = await self.pair()
        await ha.send(bytes(range(250)) * 6)
        await gb.send(b"room B")
        self.assertEqual(await ga.recv(), bytes(range(250)) * 6)
        self.assertEqual(await hb.recv(), b"room B")
        await ga.send(b"A backward")
        self.assertEqual(await ha.recv(), b"A backward")
        await ha.close()
        with self.assertRaises(ConnectionClosed):
            await ga.recv()
        await hb.send(b"still OK")
        self.assertEqual(await gb.recv(), b"still OK")

    async def test_full_and_spent_code_rejected(self):
        h, g, code = await self.pair()
        for close in (False, True):
            if close:
                await h.close()
                with self.assertRaises(ConnectionClosed):
                    await g.recv()
            visitor = await self.sock()
            await visitor.send(json.dumps(dict(op="join",code=code)))
            self.assertEqual((await self.msg(visitor))["reason"], "room_unavailable")

    async def test_orphan_host_cleanup(self):
        h, code = await self.host()
        await h.close()
        for _ in range(25):
            if code not in self.relay.rooms:
                break
            await asyncio.sleep(.01)
        self.assertNotIn(code, self.relay.rooms)

    async def test_waiting_expiry(self):
        self.relay.waiting = .05
        h, _ = await self.host()
        self.assertEqual((await self.msg(h))["reason"], "expired")

    async def test_active_idle_expiry(self):
        self.relay.idle = .06
        h, g, _ = await self.pair()
        responses = await asyncio.gather(h.recv(),g.recv(),return_exceptions=True)
        self.assertTrue(any(isinstance(r,str) and json.loads(r).get("reason")=="expired" for r in responses))

    async def test_invalid_control_and_warmup(self):
        for first in ('not json', '["join"]', '{"op":"create","target":"not-allowed"}', b"x"):
            s = await self.sock()
            await s.send(first)
            self.assertEqual((await self.msg(s))["reason"], "bad_request")
        h, _ = await self.host()
        await h.send(b"early")
        self.assertEqual((await self.msg(h))["reason"],"not_ready")

    async def test_missing_and_invalid_codes(self):
        for code in ("II00--", "9"*8, "ＡBCD、"):
            v = await self.sock()
            await v.send(json.dumps(dict(op="join",code=code)))
            self.assertEqual((await self.msg(v))["reason"],"room_unavailable")

    async def test_reject_oversized_datagram(self):
        h, g, _ = await self.pair()
        await h.send(b"x"*1501)
        with self.assertRaises(ConnectionClosed):
            await h.recv()
        with self.assertRaises(ConnectionClosed):
            await g.recv()

    async def test_room_capacity(self):
        self.relay.max_rooms=1
        await self.host()
        v=await self.sock()
        await v.send('{"op":"create"}')
        self.assertEqual((await self.msg(v))["reason"],"busy")

if __name__ == "__main__":
    unittest.main(verbosity=2)
