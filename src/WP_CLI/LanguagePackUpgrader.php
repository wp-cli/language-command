<?php

namespace WP_CLI;

use WP_CLI;

/**
 * A Language Pack Upgrader class that caches the download, and uses cached if available
 *
 * @package wp-cli
 */
class LanguagePackUpgrader extends \Language_Pack_Upgrader {
	/**
	 * Initialize the upgrade strings.
	 *
	 * Makes sure that the strings are always in English.
	 */
	public function upgrade_strings() {
		$switched_locale = function_exists( 'switch_to_locale' ) && switch_to_locale( 'en_US' );

		parent::upgrade_strings();

		if ( $switched_locale ) {
			restore_previous_locale();
		}
	}

	/**
	 * Initialize the generic strings.
	 *
	 * Makes sure that the strings are always in English.
	 */
	public function generic_strings() {
		$switched_locale = function_exists( 'switch_to_locale' ) && switch_to_locale( 'en_US' );

		parent::generic_strings();

		if ( $switched_locale ) {
			restore_previous_locale();
		}
	}

	/**
	 * Upgrades several language packs at once, caching their downloads.
	 *
	 * Each package is added to the allowlist of the HTTP cache manager, which serves it
	 * from the cache when it is there, and adds it to the cache when it is downloaded.
	 * As the cache works at the level of the HTTP API, it also covers packages that
	 * WordPress downloads concurrently before installing them.
	 *
	 * @param object[]                         $language_updates Language pack updates. See wp_get_translation_updates().
	 * @param array{clear_update_cache?: bool} $args             Other arguments. See Language_Pack_Upgrader::bulk_upgrade().
	 * @return array<mixed>|bool|\WP_Error The results of the updates, or true if there are no updates,
	 *                                     false or WP_Error for initial errors.
	 */
	public function bulk_upgrade( $language_updates = [], $args = [] ) {
		$cache_manager = WP_CLI::get_http_cache_manager();

		// Language_Pack_Upgrader::upgrade() passes false to update all available language packs.
		if ( is_array( $language_updates ) ) {
			foreach ( $language_updates as $language_update ) {
				$cache_key = self::get_cache_key( $language_update );

				if ( null !== $cache_key && isset( $language_update->package ) && is_string( $language_update->package ) ) {
					$cache_manager->whitelist_url( $language_update->package, $cache_key );
				}
			}
		}

		return parent::bulk_upgrade( $language_updates, $args );
	}

	/**
	 * Runs the update of a single language pack.
	 *
	 * @param array{package?: string, destination?: string, clear_destination?: bool, clear_working?: bool, abort_if_destination_exists?: bool, is_multi?: bool, hook_extra?: array<mixed>} $options
	 *        Options for the update. See WP_Upgrader::run().
	 * @return array<mixed>|false|\WP_Error The result of the update.
	 */
	public function run( $options ) {
		/*
		 * WP_Upgrader::run() only sets the result once a package has been installed, and
		 * Language_Pack_Upgrader::bulk_upgrade() reports the result of each update from it.
		 * Reset it, so that an update that fails does not report the result of the one before.
		 */
		$this->result = null;

		// The update command adds these fields to each update, to tell which one is being updated.
		$language_update = isset( $options['hook_extra']['language_update'] ) && is_object( $options['hook_extra']['language_update'] )
			? get_object_vars( $options['hook_extra']['language_update'] )
			: [];

		if ( isset( $language_update['Language'], $language_update['Name'], $language_update['Version'] )
			&& is_string( $language_update['Language'] ) && is_string( $language_update['Name'] ) && is_string( $language_update['Version'] ) ) {
			WP_CLI::log( "Updating '{$language_update['Language']}' translation for {$language_update['Name']} {$language_update['Version']}..." );
		}

		return parent::run( $options );
	}

	/**
	 * Returns the key under which a language pack is cached.
	 *
	 * @param object $language_update Language pack update.
	 * @return string|null The cache key, or null if the update does not have the data it is made of.
	 */
	private static function get_cache_key( $language_update ) {
		$data = get_object_vars( $language_update );

		foreach ( [ 'type', 'version', 'language', 'updated', 'package' ] as $field ) {
			if ( ! isset( $data[ $field ] ) || ! is_string( $data[ $field ] ) ) {
				return null;
			}
		}

		$slug    = isset( $data['slug'] ) && is_string( $data['slug'] ) && '' !== $data['slug'] ? $data['slug'] : 'default';
		$updated = strtotime( $data['updated'] );
		$ext     = pathinfo( $data['package'], PATHINFO_EXTENSION );

		return "translation/{$data['type']}-{$slug}-{$data['version']}-{$data['language']}-{$updated}.{$ext}";
	}
}
