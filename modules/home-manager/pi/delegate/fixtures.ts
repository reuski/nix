import { execFileSync, spawn } from "node:child_process";
import { once } from "node:events";

export const timeoutBin = execFileSync("sh", ["-c", "command -v timeout"], { encoding: "utf8" }).trim();

const terminal = `
import errno, os, pty, sys
pid, fd = pty.fork()
if pid == 0:
    os.execvp(sys.argv[1], sys.argv[1:])
os.write(fd, sys.stdin.buffer.readline())
try:
    while os.read(fd, 4096):
        pass
except OSError as error:
    if error.errno != errno.EIO:
        raise
sys.exit(os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]))
`;

export function launch(argv: string[], { env, tty = false, stdin = false }: { env?: NodeJS.ProcessEnv; tty?: boolean; stdin?: boolean } = {}) {
  const [command, ...args] = tty ? ["python3", "-c", terminal, ...argv] : argv;
  const child = spawn(command, args, { env, stdio: ["pipe", "ignore", "ignore"] });
  if (!tty && !stdin) child.stdin.end();
  return Object.assign(child, { exited: once(child, "exit").then(([code]) => code) });
}
