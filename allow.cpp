/**

allow-write-access: give the runtime user write access to /app, then wait.

Replaces the former shell command line, so the image needs no shell: the
program changes the owner of /app and everything below it to RUN_USER and
RUN_GROUP (from mwaeckerlin/scratch), lists the result, and then waits until
the container is stopped, so an orchestrator that restarts terminated
containers leaves it alone.

*/

#include <grp.h>
#include <pwd.h>
#include <signal.h>
#include <sys/stat.h>
#include <unistd.h>

#include <cstdlib>
#include <filesystem>
#include <iostream>
#include <stdexcept>
#include <string>

namespace fs = std::filesystem;

namespace {

constexpr const char *APP = "/app";

std::string
env_or(const char *name, const std::string &fallback) {
  const char *v = std::getenv(name);
  return (v && *v) ? std::string(v) : fallback;
}

void
list(const char *title) {
  std::cout << title << std::endl;
  for (const auto &entry : fs::directory_iterator(APP)) {
    struct stat st{};
    if (lstat(entry.path().c_str(), &st) != 0) continue;
    const passwd *pw = getpwuid(st.st_uid);
    const group *gr = getgrgid(st.st_gid);
    std::cout << "  " << entry.path().string() << "  " << (pw ? pw->pw_name : std::to_string(st.st_uid))
              << ":" << (gr ? gr->gr_name : std::to_string(st.st_gid)) << std::endl;
  }
}

void
own(const fs::path &path, uid_t uid, gid_t gid) {
  if (lchown(path.c_str(), uid, gid) != 0)
    throw std::runtime_error("cannot change the owner of " + path.string());
}

}  // namespace

int main() try {
  const std::string user = env_or("RUN_USER", "somebody");
  const std::string group_name = env_or("RUN_GROUP", user);
  const passwd *pw = getpwnam(user.c_str());
  if (!pw) throw std::runtime_error("unknown user " + user);
  const group *gr = getgrnam(group_name.c_str());
  if (!gr) throw std::runtime_error("unknown group " + group_name);
  const uid_t uid = pw->pw_uid;
  const gid_t gid = gr->gr_gid;

  list("before:");
  std::cout << "giving " << user << ":" << group_name << " write access to " << APP << std::endl;
  own(APP, uid, gid);
  for (const auto &entry : fs::recursive_directory_iterator(APP, fs::directory_options::none))
    own(entry.path(), uid, gid);
  list("after:");
  std::cout << "done" << std::endl;

  // wait until the container is stopped; SIGTERM ends the wait at once
  sigset_t signals;
  sigemptyset(&signals);
  sigaddset(&signals, SIGTERM);
  sigaddset(&signals, SIGINT);
  sigprocmask(SIG_BLOCK, &signals, nullptr);
  int received = 0;
  sigwait(&signals, &received);
  return 0;
} catch (const std::exception &e) {
  std::cerr << "EXCEPTION: " << e.what() << std::endl;
  return 1;
}
