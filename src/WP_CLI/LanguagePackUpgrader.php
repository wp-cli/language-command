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
