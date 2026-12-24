const { WebSocketServer } = require("ws");
const { spawn } = require("child_process");

const server = new WebSocketServer({
  host: "0.0.0.0",
  port: 6081,
  perMessageDeflate: false
});

const listeners = new Set();
let recorder;

function startRecorder() {
  if (recorder) return;

  console.log("Starting TowerAudio capture...");

  recorder = spawn("parec", [
    "--device=TowerAudio.monitor",
    "--format=s16le",
    "--rate=48000",
    "--channels=2",
    "--latency-msec=10",
    "--process-time-msec=5"
  ]);

  recorder.stdout.on("data", data => {
    for (const socket of listeners) {
      if (socket.readyState === 1) {
        socket.send(data, { binary: true, compress: false });
      }
    }
  });

  recorder.stderr.on("data", data => {
    console.log("Audio:", data.toString());
  });

  recorder.on("exit", () => {
    console.log("Audio capture stopped.");
    recorder = null;
  });

  recorder.on("error", error => {
    console.log("Recorder error:", error.message);
    recorder = null;
  });
}

server.on("connection", socket => {
  listeners.add(socket);
  console.log("Audio listener connected. Total:", listeners.size);

  startRecorder();

  socket.on("close", () => {
    listeners.delete(socket);
    console.log("Audio listener disconnected. Total:", listeners.size);
  });
});

console.log("TOWER audio server running on port 6081");
