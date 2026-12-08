package synapse.bank.user;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.NoSuchFileException;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import synapse.common.exception.BadRequestException;
import synapse.common.exception.NotFoundException;

@Service
public class AvatarStorage {

  private static final int MAX_AVATAR_BYTES = 10 * 1024 * 1024;

  private final Path root;

  public AvatarStorage(@Value("${bank.storage.avatars-dir:data/avatars}") String dir) {
    this.root = Path.of(dir).toAbsolutePath().normalize();
  }

  public void store(String userId, byte[] avatar) throws IOException {
    if (avatar == null || avatar.length == 0) {
      throw new BadRequestException("Avatar required", "Upload a non-empty image file.");
    }
    if (avatar.length > MAX_AVATAR_BYTES) {
      throw new BadRequestException("Avatar too large", "Avatar must be at most 10 MB.");
    }
    Files.createDirectories(this.root);
    Path temp = Files.createTempFile(this.root, userId + "-", ".tmp");
    Files.write(temp, avatar);
    Files.move(temp, this.path(userId), StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
  }

  public byte[] load(String userId) throws IOException {
    try {
      return Files.readAllBytes(this.path(userId));
    } catch (NoSuchFileException ex) {
      throw new NotFoundException("Avatar not found", "User " + userId + " has no avatar.");
    }
  }

  public void delete(String userId) {
    try {
      Files.deleteIfExists(this.path(userId));
    } catch (IOException ignored) {
      // Nothing to clean up.
    }
  }

  public boolean exists(String userId) {
    return Files.exists(this.path(userId));
  }

  private Path path(String userId) {
    return this.root.resolve(userId);
  }
}
