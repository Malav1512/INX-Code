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
    'Expiring Soon': expiringSoonIcon,
    'Open Cases': openCasesIcon,
    'Open RMA': activeAscIcon
};

export default class DashboardStats extends LightningElement {
    _stats = [
        { label: 'Total Servers', value: '0', icon: 'standard:server', iconClass: 'icon-box icon-box-orange', isCustomIcon: true, customIconUrl: totalServersIcon },
        { label: 'Total Customers', value: '0', icon: 'standard:groups', iconClass: 'icon-box icon-box-green', isCustomIcon: true, customIconUrl: totalCustomersIcon },
        { label: 'Active Licenses', value: '0', icon: 'standard:key', iconClass: 'icon-box icon-box-blue', isCustomIcon: true, customIconUrl: activeLicensesIcon },
        { label: 'Expiring Soon', value: '0', icon: 'standard:error', iconClass: 'icon-box icon-box-red', isCustomIcon: true, customIconUrl: expiringSoonIcon },
        { label: 'Open Cases', value: '0', icon: 'standard:case', iconClass: 'icon-box icon-box-yellow', isCustomIcon: true, customIconUrl: openCasesIcon },
        { label: 'Open RMA', value: '0', icon: 'standard:task2', iconClass: 'icon-box icon-box-purple', isCustomIcon: true, customIconUrl: activeAscIcon }
        
    ];

    @api
    get stats() {
        return this._stats;
    }

    get columnClass() {
        const len = this._stats ? this._stats.length : 0;
        if (len === 4) {
            return 'slds-col slds-size_1-of-1 slds-medium-size_1-of-2 slds-large-size_1-of-4 slds-m-bottom_small';
        }
        if (len === 3) {
            return 'slds-col slds-size_1-of-1 slds-medium-size_1-of-3 slds-m-bottom_small';
        }
        return 'slds-col slds-size_1-of-1 slds-medium-size_1-of-3 slds-large-size_1-of-6 slds-m-bottom_small';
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
                const isTotalCases = stat.label === 'Total Cases';
                const isOpen = stat.label === 'Open';
                const isInProgress = stat.label === 'In Progress';
                const isResolved = stat.label === 'Resolved';
                return {
                    ...stat,
                    isCustomIcon: false,
                    isTotalCases,
                    isOpen,
                    isInProgress,
                    isResolved,
                    isStandardIcon: !isTotalCases && !isOpen && !isInProgress && !isResolved
                };
            });
        } else {
            this._stats = [];
        }
    }
}
