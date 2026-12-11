# Comment Pull Request

`gh` CLI を使ってプルリクエストにコメントを投稿する GitHub Action です。
投稿時に本文へ HTML コメントの識別子を埋め込み、次回以降はコメント一覧から
その識別子を含むコメントを探して削除し、新しいコメントを投稿します。

## Usage

```yaml
name: Comment on PR

on:
  pull_request:

permissions:
  pull-requests: write

jobs:
  comment:
    runs-on: ubuntu-latest
    steps:
      - name: Post a comment
        uses: swiftty/actions-comment-pull-request@main
        with:
          message: |
            ビルドが完了しました。
```

`comment-id` を指定すると、同じ PR 上に複数の管理対象コメントを識別できます。

```yaml
      - name: Post a build report
        uses: swiftty/actions-comment-pull-request@main
        with:
          comment-key: build-report
          message: |
            ビルドレポート
```

`attach` に画像・動画のパスを 1 行 1 件で指定すると、`gh pr comment --attach` として展開されます。

```yaml
      - name: Post a comment with screenshots
        uses: swiftty/actions-comment-pull-request@main
        with:
          message: |
            スクリーンショットを添付します。
          attach: |
            screenshots/before.png
            screenshots/after.png
```

## Inputs

| Name          | Required | Description                                                                                                                                                |
| ------------- | -------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `message`     | yes      | コメント本文                                                                                                                                               |
| `comment-key` | no       | コメントを識別するキー。本文に `<!-- actions-comment-pull-request:<comment-id> -->` として埋め込まれる。空の場合は `<!-- actions-comment-pull-request -->` |
| `attach`      | no       | 添付する画像・動画のパスを 1 行 1 件で指定。各行が `--attach <path>` に展開される                                                                          |

## Behavior

1. `message` の末尾に識別子を HTML コメントとして付加する（レンダリング時は非表示）。
2. `gh api repos/{owner}/{repo}/issues/{pr}/comments` を 1 ページずつ取得し、本文に識別子を含む最初のコメントが見つかった時点で走査を打ち切る。
3. 見つかったコメントを `DELETE` で削除する。
4. `gh pr comment` で新しいコメントを投稿する（見つからなかった場合も同様）。

## gh コマンドの利用方針

- 新規コメント: `gh pr comment`
- コメント一覧の取得・特定コメントの削除: `gh api`

`gh pr comment --delete-last` は「自分が最後に投稿したコメント」しか削除できず、
識別子で特定したコメントを削除できないため、削除は REST API (`DELETE issues/comments/{id}`) を使っています。

## Notes

- `github.event.pull_request.number` を PR 番号として使うため、`pull_request` 系のイベントで実行してください。
- `GITHUB_TOKEN` の権限として `pull-requests: write` が必要です。
- `comment-key` には HTML コメントを壊す文字列（`--` など）を指定しないでください。
- `attach` のパスはワークフローの作業ディレクトリ基準です。`gh` の仕様に合わせて `<path>#<alt text>` 形式で alt テキストも指定できます（1 コマンド最大 50 ファイル）。
