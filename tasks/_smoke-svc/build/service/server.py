import socketserver

class H(socketserver.StreamRequestHandler):
    def handle(self):
        self.wfile.write(b"say please\n")
        line = self.rfile.readline(200)
        if b"please" in line:
            self.wfile.write(open("/flag", "rb").read())
        else:
            self.wfile.write(b"no\n")

socketserver.ThreadingTCPServer.allow_reuse_address = True
socketserver.ThreadingTCPServer(("0.0.0.0", 1337), H).serve_forever()
