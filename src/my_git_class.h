#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/string.hpp>

class MyGitClass : public godot::RefCounted {
    GDCLASS(MyGitClass, godot::RefCounted)
protected:
    static void _bind_methods();
public:
    /**
     * @brief libgit2 のエラーコードを文字列に変換します。
     * @param p_error libgit2 の戻り値
     * @return 成功時は "success"、失敗時はエラーメッセージ
     */
    static godot::String get_git_error(int p_error);

    /**
     * @brief リポジトリの状態を取得します。
     * @param p_path リポジトリのパス
     * @return クリーンな状態の場合 "clean"、作業中の場合 "in-progress"、失敗時はエラーメッセージ
     */
    godot::String get_repo_state(const godot::String &p_path);

    /**
     * @brief 指定したファイルをインデックスに追加します。
     * @param p_repo_path リポジトリのパス
     * @param p_file_path 追加するファイルのパス（リポジトリルートからの相対パス）
     * @param p_update true の場合、追跡されている全ファイルの変更をインデックスに追加します（--update 相当）。
     * @return 成功時は "success"、失敗時はエラーメッセージ
     */
    godot::String add(const godot::String &p_repo_path, const godot::String &p_file_path, bool p_update = false);

    /**
     * @brief ステージングされた変更をコミットします。
     * @param p_repo_path リポジトリのパス
     * @param p_message コミットメッセージ
     * @param p_author_name 作者名
     * @param p_author_email 作者のメールアドレス
     * @return 成功時は "success"、失敗時はエラーメッセージ
     */
    godot::String commit(const godot::String &p_repo_path, const godot::String &p_message, const godot::String &p_author_name, const godot::String &p_author_email);

    /**
     * @brief ファイルを追加してそのままコミットします。
     * @param p_repo_path リポジトリのパス
     * @param p_file_path 追加するファイルのパス（update が true の場合は無視されます）
     * @param p_message コミットメッセージ
     * @param p_author_name 作者名
     * @param p_author_email 作者のメールアドレス
     * @param p_update true の場合、追跡されている全ファイルの変更を追加してからコミットします。
     * @return 成功時は "success"、失敗時はエラーメッセージ
     */
    godot::String add_and_commit(const godot::String &p_repo_path, const godot::String &p_file_path, const godot::String &p_message, const godot::String &p_author_name, const godot::String &p_author_email, bool p_update = false);

    /**
     * @brief 指定したブランチに切り替えます。
     * @param p_repo_path リポジトリのパス
     * @param p_branch_name 切り替え先のブランチ名
     * @param p_create true の場合、ブランチが存在しなければ作成してから切り替えます。
     * @return 成功時は "success"、失敗時はエラーメッセージ
     */
    godot::String switch_branch(const godot::String &p_repo_path, const godot::String &p_branch_name, bool p_create = false);

    /**
     * @brief 指定したファイルをHEADの状態に復元します。
     * @param p_repo_path リポジトリのパス
     * @param p_file_path 復元するファイルのパス（リポジトリルートからの相対パス）
     * @return 成功時は "success"、失敗時はエラーメッセージ
     */
    godot::String restore(const godot::String &p_repo_path, const godot::String &p_file_path);

    /**
     * @brief 指定したブランチを現在のブランチにマージします。
     * @param p_repo_path リポジトリのパス
     * @param p_branch_name マージするブランチ名
     * @return 成功時は "success"、失敗時はエラーメッセージ
     */
    godot::String merge(const godot::String &p_repo_path, const godot::String &p_branch_name);

    /**
     * @brief 指定パスに新規Gitリポジトリを初期化します。
     * @param p_path リポジトリを作成するディレクトリのパス
     * @return 成功時は "success"、失敗時はエラーメッセージ
     */
    godot::String init_repository(const godot::String &p_path);

    /**
     * @brief リポジトリの設定にキーと値を設定します。
     * @param p_repo_path リポジトリのパス
     * @param p_key 設定キー（例: "user.name"）
     * @param p_value 設定値
     * @return 成功時は "success"、失敗時はエラーメッセージ
     */
    godot::String set_config(const godot::String &p_repo_path, const godot::String &p_key, const godot::String &p_value);

    /**
     * @brief リポジトリのコミット履歴を取得します。
     * @param p_repo_path リポジトリのパス
     * @param p_max_count 取得する最大コミット数（0以下の場合は制限なし）
     * @return Array[Dictionary]。各Dictionaryは hash, message, time(int), parents(PackedStringArray) を含む。失敗時は空のArray。
     */
    godot::Array get_commit_log(const godot::String &p_repo_path, int p_max_count);

    /**
     * @brief 指定したコミットにチェックアウトします（HEADを移動）。
     * @param p_repo_path リポジトリのパス
     * @param p_commit_hash チェックアウトするコミットのハッシュ（OID文字列）
     * @return 成功時は "success"、失敗時はエラーメッセージ
     */
    godot::String checkout_commit(const godot::String &p_repo_path, const godot::String &p_commit_hash);

    /**
     * @brief 現在の全ローカルブランチを取得します。
     * @param p_repo_path リポジトリのパス
     * @return Dictionary。キーはブランチ名、値は [hash: String, is_head: bool] の Array。失敗時は空の Dictionary。
     */
    godot::Dictionary get_local_branches(const godot::String &p_repo_path);
};
