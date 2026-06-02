import { LightningElement, api } from 'lwc';
import totalServersIcon from '@salesforce/resourceUrl/totalservers_icon';
import totalCustomersIcon from '@salesforce/resourceUrl/totalcustomers_icon';
import activeLicensesIcon from '@salesforce/resourceUrl/activelicenses_icon';
import openCasesIcon from '@salesforce/resourceUrl/opencases_icon';
import activeAscIcon from '@salesforce/resourceUrl/activeasc_icon';
import expiringSoonIcon from '@salesforce/resourceUrl/expiringsoon_icon';

const labelToIconMap = {
    'Total Servers': totalServersIcon,
    'Total Customers': totalCustomersIcon,
    'Active Licenses': activeLicensesIcon,
    'Open Cases': openCasesIcon,
    'Open Tasks': activeAscIcon,
    'Expiring Soon': expiringSoonIcon
};

export default class DashboardStats extends LightningElement {
    _stats = [
        { label: 'Total Servers', value: '0', icon: 'standard:server', iconClass: 'icon-box icon-box-orange', isCustomIcon: true, customIconUrl: totalServersIcon },
        { label: 'Total Customers', value: '0', icon: 'standard:groups', iconClass: 'icon-box icon-box-green', isCustomIcon: true, customIconUrl: totalCustomersIcon },
        { label: 'Active Licenses', value: '0', icon: 'standard:key', iconClass: 'icon-box icon-box-blue', isCustomIcon: true, customIconUrl: activeLicensesIcon },
        { label: 'Open Cases', value: '0', icon: 'standard:case', iconClass: 'icon-box icon-box-yellow', isCustomIcon: true, customIconUrl: openCasesIcon },
        { label: 'Open Tasks', value: '0', icon: 'standard:task2', iconClass: 'icon-box icon-box-purple', isCustomIcon: true, customIconUrl: activeAscIcon },
        { label: 'Expiring Soon', value: '0', icon: 'standard:error', iconClass: 'icon-box icon-box-red', isCustomIcon: true, customIconUrl: expiringSoonIcon }
    ];

    @api
    get stats() {
        return this._stats;
    }
    set stats(value) {
        if (value) {
            this._stats = value.map(stat => {
                const customIcon = labelToIconMap[stat.label];
                if (customIcon) {
                    return {
                        ...stat,
                        isCustomIcon: true,
                        customIconUrl: customIcon
                    };
                }
                return {
                    ...stat,
                    isCustomIcon: false
                };
            });
        } else {
            this._stats = [];
        }
    }
}
