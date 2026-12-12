<?php
declare(strict_types=1);

final class CategoryNameConflictException extends RuntimeException
{
}

final class CategoryRepository
{
    public function __construct(private PDO $pdo)
    {
    }

    /** @return array<int, array<string, mixed>> */
    public function all(): array
    {
        return $this->pdo
            ->query(
                'SELECT id, nama AS nama_kategori, deskripsi, created_at
                 FROM categories
                 ORDER BY nama COLLATE NOCASE'
            )
            ->fetchAll();
    }

    /** @return array<string, mixed>|null */
    public function find(int $id): ?array
    {
        $statement = $this->pdo->prepare(
            'SELECT id, nama AS nama_kategori, deskripsi, created_at
             FROM categories
             WHERE id = :id'
        );
        $statement->execute([':id' => $id]);
        $category = $statement->fetch();

        return $category === false ? null : $category;
    }

    /** @return array<string, mixed> */
    public function create(string $name, ?string $description): array
    {
        // The central schema has no unique index on categories.nama. Keep
        // case-insensitive uniqueness in the same atomic INSERT statement.
        $statement = $this->pdo->prepare(
            'INSERT INTO categories (nama, deskripsi)
             SELECT :nama, :deskripsi
             WHERE NOT EXISTS (
                 SELECT 1 FROM categories
                 WHERE nama = :existing_name COLLATE NOCASE
             )'
        );
        $statement->execute([
            ':nama' => $name,
            ':deskripsi' => $description,
            ':existing_name' => $name,
        ]);
        if ($statement->rowCount() === 0) {
            throw new CategoryNameConflictException('Nama kategori sudah digunakan.');
        }

        return $this->find((int) $this->pdo->lastInsertId())
            ?? throw new RuntimeException('Kategori yang baru dibuat tidak ditemukan.');
    }

    /** @return array<string, mixed>|null */
    public function update(int $id, string $name, ?string $description): ?array
    {
        if ($this->find($id) === null) {
            return null;
        }

        $statement = $this->pdo->prepare(
            'UPDATE categories
             SET nama = :nama, deskripsi = :deskripsi
             WHERE id = :id
               AND NOT EXISTS (
                   SELECT 1 FROM categories
                   WHERE nama = :existing_name COLLATE NOCASE
                     AND id <> :other_id
               )'
        );
        $statement->execute([
            ':nama' => $name,
            ':deskripsi' => $description,
            ':id' => $id,
            ':existing_name' => $name,
            ':other_id' => $id,
        ]);
        if ($statement->rowCount() === 0) {
            $duplicate = $this->pdo->prepare(
                'SELECT 1 FROM categories
                 WHERE nama = :nama COLLATE NOCASE AND id <> :id'
            );
            $duplicate->execute([':nama' => $name, ':id' => $id]);
            if ($duplicate->fetchColumn() !== false) {
                throw new CategoryNameConflictException('Nama kategori sudah digunakan.');
            }
        }

        return $this->find($id);
    }

    /**
     * @return string|null A conflict message if the category is in use.
     */
    public function delete(int $id): ?string
    {
        if ($this->find($id) === null) {
            return null;
        }

        // Atomic usage guard is required because the schema's FK uses SET NULL.
        // A normal DELETE would silently detach items from their category.
        $statement = $this->pdo->prepare(
            'DELETE FROM categories
             WHERE id = :id
               AND NOT EXISTS (
                   SELECT 1 FROM items WHERE id_kategori = :used_id
               )'
        );
        $statement->execute([':id' => $id, ':used_id' => $id]);
        if ($statement->rowCount() === 0) {
            return 'Kategori masih digunakan oleh data barang.';
        }

        return 'deleted';
    }
}
