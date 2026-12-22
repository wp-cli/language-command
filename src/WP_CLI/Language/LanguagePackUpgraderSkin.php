<?php

namespace WP_CLI\Language;

use WP_CLI;
use WP_CLI\UpgraderSkin;

/**
 * An upgrader skin for updating several language packs at once.
 *
 * WordPress 7.3 and later only download language packs concurrently when the upgrader
 * does not override WP_Upgrader::run(), so what needs to happen before each update
 * is done here instead.
 *
 * @package wp-cli
 */
class LanguagePackUpgraderSkin extends UpgraderSkin {

	/**
	 * The language pack update that is being run.
	 *
	 * Set by Language_Pack_Upgrader::bulk_upgrade() before each update.
	 *
	 * @var object|null
	 */
	public $language_update;

	/**
	 * Runs before the update of a single language pack.
	 *
	 * @return void
	 */
	public function before() {
		/*
		 * WP_Upgrader::run() only sets the result once a package has been installed, and
		 * Language_Pack_Upgrader::bulk_upgrade() reports the result of each update from it.
		 * Reset it, so that an update that fails does not report the result of the one before.
		 */
		if ( $this->upgrader instanceof \WP_Upgrader ) {
			$this->upgrader->result = null;
		}

		// The update command adds these fields to each update, to tell which one is being updated.
		$language_update = is_object( $this->language_update ) ? get_object_vars( $this->language_update ) : [];

		if ( isset( $language_update['Language'], $language_update['Name'], $language_update['Version'] )
			&& is_string( $language_update['Language'] ) && is_string( $language_update['Name'] ) && is_string( $language_update['Version'] ) ) {
			WP_CLI::log( "Updating '{$language_update['Language']}' translation for {$language_update['Name']} {$language_update['Version']}..." );
		}
	}
}
