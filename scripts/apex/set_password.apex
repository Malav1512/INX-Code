User u = [SELECT Id FROM User WHERE Username LIKE 'acmpartner@invixium%' ORDER BY CreatedDate DESC LIMIT 1];
System.setPassword(u.Id, 'Invixium@2026');
System.debug('Password set successfully for: ' + u.Id);
