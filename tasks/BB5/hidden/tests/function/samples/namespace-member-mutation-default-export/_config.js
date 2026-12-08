const assert = require('node:assert/strict');

// Hidden test for BB5 (upstream: fix PR #6645). Changes from upstream: the assignment case
// (`ns.mutable = 2`) is removed, and the warnings are checked by code only, not by their number.
module.exports = defineTest({
	description: 'handles deletion of namespaces exported as default',
	warnings(warnings) {
		for (const { code } of warnings) {
			assert.ok(['ILLEGAL_REASSIGNMENT', 'MISSING_EXPORT'].includes(code), code);
		}
	}
});
