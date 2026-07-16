import { LightningElement, api } from 'lwc';
import totalServersIcon from '@salesforce/resourceUrl/totalservers_icon';
import totalCustomersIcon from '@salesforce/resourceUrl/totalcustomers_icon';
import activeLicensesIcon from '@salesforce/resourceUrl/activelicenses_icon';
import openCasesIcon from '@salesforce/resourceUrl/opencases_icon';
import inProgressCasesIcon from '@salesforce/resourceUrl/inProgress';
import resolvedCasesIcon from '@salesforce/resourceUrl/resolvedCase';
import newCasesIcon from '@salesforce/resourceUrl/openCases';
import totalCasesIcon from '@salesforce/resourceUrl/totalCases';
import activeAscIcon from '@salesforce/resourceUrl/activeasc_icon';
import expiringSoonIcon from '@salesforce/resourceUrl/expiringsoon_icon';

const labelToIconMap = {
    'Total Customers': totalCustomersIcon,
    'Total Servers': totalServersIcon,
    'Active Licenses': activeLicensesIcon,
    'Expiring Soon': expiringSoonIcon,
    'Open Cases': openCasesIcon,
    'Total Cases': totalCasesIcon,
    'New': newCasesIcon,
    'Pending': inProgressCasesIcon,
    'Resolved': resolvedCasesIcon,
    'Close': openCasesIcon,
    'Open RMA': activeAscIcon
};

export default class DashboardStats extends LightningElement {
    _stats = [
        { label: 'Total Customers', value: '0', icon: 'standard:groups', iconClass: 'icon-box icon-box-green', isCustomIcon: true, customIconUrl: totalCustomersIcon },
        { label: 'Total Servers', value: '0', icon: 'standard:server', iconClass: 'icon-box icon-box-orange', isCustomIcon: true, customIconUrl: totalServersIcon },
        { label: 'Active Licenses', value: '0', icon: 'standard:key', iconClass: 'icon-box icon-box-blue', isCustomIcon: true, customIconUrl: activeLicensesIcon },
        { label: 'Expiring Soon', value: '0', icon: 'standard:error', iconClass: 'icon-box icon-box-red', isCustomIcon: true, customIconUrl: expiringSoonIcon },
        { label: 'Open Cases', value: '0', icon: 'standard:case', iconClass: 'icon-box icon-box-yellow', isCustomIcon: true, customIconUrl: openCasesIcon },
        { label: 'New', value: '0', icon: 'standard:announcement', iconClass: 'icon-box icon-box-blue', isCustomIcon: true, customIconUrl: newCasesIcon },
        { label: 'In Progress', value: '0', icon: 'standard:announcement', iconClass: 'icon-box icon-box-blue', isCustomIcon: true, customIconUrl: inProgressCasesIcon },
        { label: 'Resolved', value: '0', icon: 'standard:announcement', iconClass: 'icon-box icon-box-green', isCustomIcon: true, customIconUrl: resolvedCasesIcon },
        { label: 'Close', value: '0', icon: 'standard:announcement', iconClass: 'icon-box icon-box-yellow', isCustomIcon: true, customIconUrl: openCasesIcon },
        { label: 'Total Cases', value: '0', icon: 'standard:announcement', iconClass: 'icon-box icon-box-green', isCustomIcon: true, customIconUrl: totalCasesIcon },
        { label: 'Closed Cases', value: '0', icon: 'standard:announcement', iconClass: 'icon-box icon-box-green', isCustomIcon: true, customIconUrl: openCasesIcon },
        { label: 'Open RMA', value: '0', icon: 'standard:task2', iconClass: 'icon-box icon-box-purple', isCustomIcon: true, customIconUrl: activeAscIcon }
    ];

    @api
    get stats() {
        return this._stats;
    }

    get isCaseStats() {
        if (!this._stats || this._stats.length === 0) return false;
        return this._stats.some(s => s.label === 'Total Cases');
    }

    get leftStats() {
        const total = this._stats.find(s => s.label === 'Total Cases') || { label: 'Total Cases', value: '0' };
        const newStat = this._stats.find(s => s.label === 'New') || { label: 'New', value: '0' };
        const open = this._stats.find(s => s.label === 'Open') || { label: 'Open', value: '0' };
        const pending = this._stats.find(s => s.label === 'Pending') || { label: 'Pending', value: '0' };
        return { total, new: newStat, open, pending };
    }

    get rightStats() {
        const resolved = this._stats.find(s => s.label === 'Resolved') || { label: 'Resolved', value: '0' };
        const closed = this._stats.find(s => s.label === 'Close' || s.label === 'Closed' || s.label === 'Closed Cases') || { label: 'Closed', value: '0' };
        const closedMapped = { ...closed, label: 'Closed' };
        const rma = this._stats.find(s => s.label === 'Open RMA') || { label: 'Open RMA', value: '0' };
        return { resolved, closed: closedMapped, rma };
    }

    get columnClass() {
        return 'slds-col stat-column';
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
                const isOpen = stat.label === 'Open Cases';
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