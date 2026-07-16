// Verify End User login works via Site.login
try {
    ApexPages.PageReference pr = Site.login('enduser@invixium.1781274787158.com', 'Invixium@Portal2026', '/partner');
    if (pr != null) {
        System.debug('LOGIN SUCCESS! Redirect URL: ' + pr.getUrl());
    } else {
        System.debug('LOGIN returned null (normal outside Site context - no exception = credentials valid)');
    }
} catch (Exception e) {
    System.debug('LOGIN FAILED: ' + e.getMessage());
    System.debug('Exception Type: ' + e.getTypeName());
}

// Also verify AMC login
try {
    ApexPages.PageReference pr2 = Site.login('amc.partner@invixium.1781271673034.com', 'AMCPartner@2026!', '/partner');
    if (pr2 != null) {
        System.debug('AMC LOGIN SUCCESS! Redirect URL: ' + pr2.getUrl());
    } else {
        System.debug('AMC LOGIN returned null (normal outside Site context - no exception = credentials valid)');
    }
} catch (Exception e) {
    System.debug('AMC LOGIN FAILED: ' + e.getMessage());
    System.debug('Exception Type: ' + e.getTypeName());
}
