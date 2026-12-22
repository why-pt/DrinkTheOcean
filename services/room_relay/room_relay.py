"""Isolated two-seat relay for Drink the Ocean. No arbitrary peers or destinations."""
import argparse
import asyncio
import json
import logging
import secrets
import time
from dataclasses import dataclass, field

from websockets.asyncio.server import ServerConnection, serve
from websockets.exceptions import ConnectionClosed

ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
PACKET_LIMIT = 1500


class Rejected(Exception):
    """Fixed wire-safe error identifier."""


class Bucket:
    def __init__(self, burst, per_second):
        self.burst = burst
        self.rate = per_second
        self.credit = burst
        self.last = time.monotonic()

    def take(self, n=1):
        now = time.monotonic()
        self.credit = min(self.burst, self.credit + (now - self.last) * self.rate)
        self.last = now
        if n > self.credit:
            return False
        self.credit -= n
        return True


@dataclass
class Room:
    code: str
    host: ServerConnection
    guest: ServerConnection | None = None
    opened: float = field(default_factory=time.monotonic)
    last_data: float = field(default_factory=time.monotonic)
    ready: asyncio.Event = field(default_factory=asyncio.Event)
    closed: bool = False


class RoomRelay:
    def __init__(self, *, max_rooms=128, max_clients=320, waiting=300.,
                 idle=120., lifetime=4*3600., handshake=8., tick=5.):
        self.rooms = {}
        self.clients = 0
        self.max_rooms = max_rooms
        self.max_clients = max_clients
        self.waiting = waiting
        self.idle = idle
        self.lifetime = lifetime
        self.handshake = handshake
        self.tick = tick
        # A global cap doesn't depend on untrusted X-Forwarded-For values.
        self.enroll = Bucket(120, 10)

    async def text(self, ws, **fields):
        await asyncio.wait_for(ws.send(json.dumps(fields, separators=(",", ":"))), 3.)

    async def pair_loop(self, ws, room):
        packets = Bucket(300, 180)
        bandwidth = Bucket(240_000, 180_000)
        while not room.closed:
            now = time.monotonic()
            deadline = min(room.opened + self.lifetime,
                           room.opened + self.waiting if room.guest is None
                           else room.last_data + self.idle)
            if deadline <= now:
                raise Rejected("expired")
            try:
                data = await asyncio.wait_for(ws.recv(), min(deadline-now, self.tick))
            except TimeoutError:
                continue
            if type(data) is not bytes or not 1 <= len(data) <= PACKET_LIMIT:
                raise Rejected("bad_frame")
            if room.guest is None:
                raise Rejected("not_ready")
            if not packets.take() or not bandwidth.take(len(data)):
                raise Rejected("rate_limited")
            # Ensure READY always precedes any ENet payload on either socket.
            await asyncio.wait_for(room.ready.wait(), 3.)
            if room.closed:
                break
            peer = room.guest if ws is room.host else room.host
            await asyncio.wait_for(peer.send(data), 3.)
            room.last_data = time.monotonic()

    async def handle(self, ws):
        room = None
        self.clients += 1
        try:
            if self.clients > self.max_clients or not self.enroll.take():
                raise Rejected("busy")
            if ws.request is None or ws.request.path not in ("/", "/room"):
                raise Rejected("bad_path")
            first = await asyncio.wait_for(ws.recv(), self.handshake)
            if type(first) is not str or len(first) > 160:
                raise Rejected("bad_request")
            try:
                cmd = json.loads(first)
            except (ValueError, RecursionError):
                raise Rejected("bad_request") from None
            if type(cmd) is not dict:
                raise Rejected("bad_request")
            if cmd == {"op":"create"}:
                if len(self.rooms) >= self.max_rooms:
                    raise Rejected("busy")
                code = "".join(secrets.choice(ALPHABET) for _ in range(8))
                while code in self.rooms:
                    code = "".join(secrets.choice(ALPHABET) for _ in range(8))
                room = Room(code, ws)
                self.rooms[code] = room
                await self.text(ws, op="created", code=code)
            elif cmd.get("op") == "join" and type(cmd.get("code")) is str and set(cmd) == {"op","code"}:
                raw = cmd["code"]
                canonical = raw.upper().replace(" ", "").replace("-", "")
                if not raw.isascii() or len(canonical) != 8 or any(c not in ALPHABET for c in canonical):
                    raise Rejected("room_unavailable")
                candidate = self.rooms.get(canonical)
                if (candidate is None or candidate.closed or candidate.guest is not None
                        or time.monotonic() >= candidate.opened + self.waiting):
                    raise Rejected("room_unavailable")
                room = candidate
                room.guest = ws
                room.last_data = time.monotonic()
                await self.text(room.host, op="ready")
                await self.text(ws, op="ready")
                room.ready.set()
            else:
                raise Rejected("bad_request")
            await self.pair_loop(ws, room)
        except (Rejected, TimeoutError) as error:
            reason = str(error) if isinstance(error, Rejected) else "timeout"
            try:
                await self.text(ws, op="error", reason=reason)
            except (ConnectionClosed, TimeoutError):
                pass
        except ConnectionClosed:
            pass
        finally:
            self.clients -= 1
            if room is not None and not room.closed:
                room.closed = True
                self.rooms.pop(room.code, None)
                room.ready.set()
                other = room.guest if ws is room.host else room.host
                if other is not None:
                    await other.close(code=1000, reason="peer_left")


def listener(relay, port):
    # Native client only. Loopback and no browser Origin are intentional.
    return serve(relay.handle, "127.0.0.1", port, origins=[None],
                 max_size=PACKET_LIMIT, compression=None, max_queue=8,
                 write_limit=12_000, open_timeout=8, ping_interval=20,
                 ping_timeout=20, close_timeout=2, server_header=None)


async def main(port):
    # Do not log addresses, codes, payloads, headers or query strings.
    logging.getLogger("websockets.server").setLevel(logging.CRITICAL)
    async with listener(RoomRelay(), port) as server:
        print(f"Drink the Ocean private room service listening on loopback:{port}", flush=True)
        await server.serve_forever()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()
    if not 1 <= args.port <= 65535:
        parser.error("--port must be 1..65535")
    asyncio.run(main(args.port))
