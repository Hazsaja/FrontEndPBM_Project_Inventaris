<?php
declare(strict_types=1);

final class CategoryRepository
{
    public function __construct(private PDO $pdo)
    {
    }

    /** @return array<int, array<string, mixed>> */
    public function all(): array
    {
        return $this->pdo
            ->query('SELECT id, nama_kategori, deskripsi, created_at FROM kategori ORDER BY nama_kategori')
            ->fetchAll();
    }

    /** @return array<string, mixed>|null */
    public function find(int $id): ?array
    {
        $statement = $this->pdo->prepare(
            'SELECT id, nama_kategori, deskripsi, created_at FROM kategori WHERE id = :id'
        );
        $statement->execute([':id' => $id]);
        $category = $statement->fetch();

        return $category === false ? null : $category;
    }

    /** @return array<string, mixed> */
    public function create(string $name, ?string $description): array
    {
        $statement = $this->pdo->prepare(
            'INSERT INTO kategori (nama_kategori, deskripsi)
             VALUES (:nama_kategori, :deskripsi)'
        );
        $statement->execute([
            ':nama_kategori' => $name,
            ':deskripsi' => $description,
        ]);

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
            'UPDATE kategori
             SET nama_kategori = :nama_kategori, deskripsi = :deskripsi
             WHERE id = :id'
        );
        $statement->execute([
            ':nama_kategori' => $name,
            ':deskripsi' => $description,
            ':id' => $id,
        ]);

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

        // This module does not create or own a barang table. If a future
        // shared backend schema adds one, protect referenced categories.
        $tableExists = $this->pdo->query(
            "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'barang'"
        )->fetchColumn();
        if ($tableExists !== false) {
            $columns = $this->pdo->query('PRAGMA table_info(barang)')->fetchAll();
            $hasCategoryId = false;
            foreach ($columns as $column) {
                if ($column['name'] === 'kategori_id') {
                    $hasCategoryId = true;
                    break;
                }
            }
            if ($hasCategoryId) {
                $usage = $this->pdo->prepare(
                    'SELECT COUNT(*) FROM barang WHERE kategori_id = :id'
                );
                $usage->execute([':id' => $id]);
                if ((int) $usage->fetchColumn() > 0) {
                    return 'Kategori masih digunakan oleh data barang.';
                }
            }
        }

        $statement = $this->pdo->prepare('DELETE FROM kategori WHERE id = :id');
        $statement->execute([':id' => $id]);

        return 'deleted';
    }
}
