User u = [SELECT Id, Username FROM User WHERE Username = 'amc.partner@invixium.1781271673034.com' LIMIT 1];
System.setPassword(u.Id, 'AMCPartner@2026!');
System.debug('Password reset to AMCPartner@2026! for user: ' + u.Username);
